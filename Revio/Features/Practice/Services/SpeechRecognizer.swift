#if os(iOS)
@preconcurrency import AVFoundation
import Speech

/// Turns English speech into text on the device. The audio is never stored or sent anywhere.
actor SpeechRecognizer: SpeechListening {
    private var engine: AVAudioEngine?
    private var analyzer: SpeechAnalyzer?
    private var input: AsyncStream<AnalyzerInput>.Continuation?
    private var output: AsyncThrowingStream<SpeechEvent, any Error>.Continuation?
    private var results: Task<Void, Never>?
    private var watchers: [Task<Void, Never>] = []
    private var usesAudioSession = false
    private var isClosed = false

    func start(hints: [String]) async throws -> AsyncThrowingStream<SpeechEvent, any Error> {
        guard await AVAudioApplication.requestRecordPermission() else { throw SpeechProblem.microphoneDenied }
        try checkOpen()

        let transcriber = try await Self.makeTranscriber()
        let modules = [transcriber.module]
        guard await AssetInventory.status(forModules: modules) != .unsupported else { throw SpeechProblem.unsupported }
        // Only the first use downloads anything.
        if let download = try await AssetInventory.assetInstallationRequest(supporting: modules) {
            try checkOpen()
            try await download.downloadAndInstall()
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: modules) else {
            throw SpeechProblem.unsupported
        }
        try checkOpen()

        let analyzer = SpeechAnalyzer(modules: modules)
        self.analyzer = analyzer
        let context = AnalysisContext()
        context.contextualStrings[.general] = hints
        // Hints only help. Listening works without them.
        try? await analyzer.setContext(context)
        try await analyzer.prepareToAnalyze(in: format)
        try checkOpen()

        let (audio, input) = AsyncStream.makeStream(of: AnalyzerInput.self)
        let (events, output) = AsyncThrowingStream.makeStream(of: SpeechEvent.self)
        self.input = input; self.output = output
        results = Task {
            do {
                switch transcriber {
                case .speech(let module): try await Self.report(module, to: output) { $0.text }
                case .dictation(let module): try await Self.report(module, to: output) { $0.text }
                }
                output.finish()
            } catch {
                output.finish(throwing: error)
            }
        }
        try await analyzer.start(inputSequence: audio)
        try checkOpen()
        try startMicrophone(format: format, input: input, output: output)
        return events
    }

    func stop() async {
        stopMicrophone()
        try? await analyzer?.finalizeAndFinishThroughEndOfInput()
    }

    func cancel() async {
        isClosed = true
        stopMicrophone()
        results?.cancel(); results = nil
        output?.finish(); output = nil
        let analyzer = analyzer
        self.analyzer = nil
        await analyzer?.cancelAndFinishNow()
    }

    /// Cancelling can happen during any wait, and nothing may start after it.
    private func checkOpen() throws {
        if isClosed || Task.isCancelled { throw CancellationError() }
    }

    private func startMicrophone(format: AVAudioFormat, input: AsyncStream<AnalyzerInput>.Continuation,
                                 output: AsyncThrowingStream<SpeechEvent, any Error>.Continuation) throws {
        let session = AVAudioSession.sharedInstance()
        usesAudioSession = true
        try session.setCategory(.record, mode: .default, options: .allowBluetoothHFP)
        try session.setActive(true)

        let engine = AVAudioEngine()
        self.engine = engine
        let recorded = engine.inputNode.outputFormat(forBus: 0)
        // Installing a tap without a working microphone would crash.
        guard recorded.sampleRate > 0, recorded.channelCount > 0,
              let converter = SpeechAudioConverter(from: recorded, to: format) else { throw SpeechProblem.failed }
        engine.inputNode.installTap(onBus: 0, bufferSize: 2048, format: recorded,
                                    block: Self.tap(converter, input: input, output: output))
        engine.prepare()
        try engine.start()

        // A phone call, Siri or unplugged headphones end the recording and keep the words.
        for name in [AVAudioSession.interruptionNotification, .AVAudioEngineConfigurationChange,
                     AVAudioSession.mediaServicesWereResetNotification] {
            let source: AnyObject? = name == .AVAudioEngineConfigurationChange ? engine : nil
            let changes = NotificationCenter.default.notifications(named: name, object: source).map { _ in }
            watchers.append(Task { [weak self] in
                for await _ in changes {
                    await self?.stop()
                    return
                }
            })
        }
    }

    private func stopMicrophone() {
        watchers.forEach { $0.cancel() }
        watchers = []
        if let engine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        engine = nil
        input?.finish(); input = nil
        if usesAudioSession {
            usesAudioSession = false
            // Lets the learner's music continue.
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    /// Runs on the audio thread, so it must not belong to any actor.
    private nonisolated static func tap(
        _ converter: SpeechAudioConverter, input: AsyncStream<AnalyzerInput>.Continuation,
        output: AsyncThrowingStream<SpeechEvent, any Error>.Continuation
    ) -> @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void {
        { buffer, _ in
            output.yield(.level(SpeechAudioConverter.level(of: buffer)))
            if let converted = converter.convert(buffer) { input.yield(AnalyzerInput(buffer: converted)) }
        }
    }

    private nonisolated static func report<Module: SpeechModule>(
        _ module: Module, to output: AsyncThrowingStream<SpeechEvent, any Error>.Continuation,
        text: (Module.Result) -> AttributedString
    ) async throws {
        var settled = ""
        for try await result in module.results {
            let heard = SpokenAnswer.join(settled, String(text(result).characters))
            if result.isFinal { settled = heard }
            output.yield(.heard(heard))
        }
    }

    private enum Transcriber {
        case speech(SpeechTranscriber), dictation(DictationTranscriber)

        var module: any SpeechModule {
            switch self {
            case .speech(let module): module
            case .dictation(let module): module
            }
        }
    }

    private static func makeTranscriber() async throws -> Transcriber {
        // Keeps the learner's own kind of English, such as British spelling.
        let english = Locale.current.language.languageCode == .english ? Locale.current : Locale(identifier: "en_US")
        if SpeechTranscriber.isAvailable, let locale = await SpeechTranscriber.supportedLocale(equivalentTo: english) {
            return .speech(SpeechTranscriber(locale: locale, preset: .progressiveTranscription))
        }
        if let locale = await DictationTranscriber.supportedLocale(equivalentTo: english) {
            return .dictation(DictationTranscriber(locale: locale, preset: .progressiveLongDictation))
        }
        throw SpeechProblem.unsupported
    }
}

/// Used only by the audio thread, one buffer at a time.
private nonisolated final class SpeechAudioConverter: @unchecked Sendable {
    private let converter: AVAudioConverter
    private let format: AVAudioFormat

    init?(from source: AVAudioFormat, to format: AVAudioFormat) {
        guard let converter = AVAudioConverter(from: source, to: format) else { return nil }
        converter.primeMethod = .none
        self.converter = converter
        self.format = format
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        let ratio = format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 16
        guard let converted = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        nonisolated(unsafe) var isUsed = false
        nonisolated(unsafe) let source = buffer
        var error: NSError?
        let status = converter.convert(to: converted, error: &error) { _, inputStatus in
            inputStatus.pointee = isUsed ? .noDataNow : .haveData
            defer { isUsed = true }
            return isUsed ? nil : source
        }
        return status == .error || converted.frameLength == 0 ? nil : converted
    }

    /// Quiet rooms sit near 0 and normal speech fills most of the range.
    static func level(of buffer: AVAudioPCMBuffer) -> Double {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        let count = Int(buffer.frameLength)
        var sum: Float = 0
        for index in 0..<count { sum += samples[index] * samples[index] }
        let decibels = 20 * log10(max(Double((sum / Float(count)).squareRoot()), 0.000_001))
        return min(1, max(0, (decibels + 50) / 40))
    }
}
#endif
