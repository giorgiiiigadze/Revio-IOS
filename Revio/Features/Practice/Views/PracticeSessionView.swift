import SwiftUI

struct PracticeSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(SessionCountdown.self) private var countdown: SessionCountdown?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model: PracticeSessionModel
    @State private var confirmingExit = false
    @State private var showingExplanation = false
    @State private var hasShownExercise = false
    /// The exercise is taller than the screen.
    @State private var pageScrolls = false
    /// Set when this session is the first one finished today.
    @State private var relitWeek: StreakWeek?
    @State private var showingStreak = false
    /// Set for a moment after every fifth correct answer in a row.
    @State private var strike: ComboStrike?
    /// The progress bar in global coordinates, which the combo's lightning hits.
    @State private var progressBar = CGRect.zero
    /// The brain and count in the header, in global coordinates.
    @State private var xpCount = CGRect.zero
    @State private var coinFlight: BonusCoinFlight?
    /// Outlives the feedback, so the coin can land after the next question has opened.
    @State private var bonusReward: BonusReward?
    private var isCovered: Bool { confirmingExit || showingExplanation }
    private var restartPreview: (() -> Void)?
    /// A round of earlier mistakes: orange, without XP or combos, and it closes itself after the last one.
    private var isRedo = false

    init(auth: AuthService, target: PracticeTarget, isRedo: Bool = false, restartPreview: (() -> Void)? = nil) {
        _model = State(initialValue: PracticeSessionModel(auth: auth, launch: .practice(target)))
        self.isRedo = isRedo
        self.restartPreview = restartPreview
    }
    init(auth: AuthService, launch: SessionLaunch) {
        _model = State(initialValue: PracticeSessionModel(auth: auth, launch: launch))
    }

    var body: some View {
        GeometryReader { geometry in
            let page = model.current?.id
            ZStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: RevioDesign.Spacing.medium) {
                        if let result = model.result, model.isCompleted {
                            PracticeCompletionView(
                                result: result,
                                xpEarned: model.xpEarned,
                                loadXPTotal: {
                                    if let total = result.xp?.total { return total }
                                    return try? await PracticeService(auth: model.service.auth).xpTotal()
                                }
                            ) { leaveCompletedSession() }
                        } else if model.isAbandoned {
                            Text("This session was ended. Your recorded answers are saved.")
                            Button("Return") { dismiss() }
                        } else {
                            if let exercise = model.current {
                                if isRedo {
                                    PreviousMistakeBadge()
                                } else if model.isBonus {
                                    BonusXPBadge()
                                }
                                if hasOwnTitle {
                                    exerciseContent(exercise)
                                } else if usesAnswerBoxes {
                                    ExerciseQuestionText(question: exercise.question)
                                    // The stack already adds its own spacing above the answers.
                                    exerciseContent(exercise)
                                        .padding(.top, RevioDesign.Spacing.section - RevioDesign.Spacing.medium)
                                } else {
                                    ExercisePromptView(type: exercise.exercise_type, question: exercise.question)
                                    exerciseContent(exercise)
                                    if isFlashcard, model.feedback == nil {
                                        ExerciseActionsView(model: model, isFlashcard: true)
                                    }
                                }
                                if let strike {
                                    ComboStrikeTitle(strike: strike)
                                        .id(strike.id)
                                        .transition(.opacity)
                                }
                            } else if model.readyToComplete, isRedo {
                                // Closing, see below.
                                EmptyView()
                            } else if model.readyToComplete, model.isSingleExercise {
                                Button { closeSingleExercise() } label: {
                                    BusyLabel(title: "Done", isBusy: model.isClosing,
                                              tint: colorScheme == .dark ? .black : .white)
                                }
                                .modifier(ExercisePrimaryActionStyle())
                            } else if model.readyToComplete {
                                Text("All exercises are resolved. Finish to save your results and schedule recalls.")
                                Button { Task { await finish() } } label: {
                                BusyLabel(title: "Finish session", isBusy: model.isLoading,
                                          tint: colorScheme == .dark ? .black : .white)
                            }
                                    .modifier(ExercisePrimaryActionStyle())
                            } else if model.session == nil && !model.isLoading {
                                Button("Open or recover session") { Task { await model.load() } }
                            }
                            if let error = model.error {
                                Text(error).foregroundStyle(RevioDesign.Colors.error)
                                if model.session != nil { Button("Refresh saved session") { Task { await model.recover() } } }
                            }
                            if model.isLoading, model.session == nil {
                                ProgressView()
                                    .accessibilityLabel("Opening your session")
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, RevioDesign.Spacing.section)
                            }
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .topLeading)
                    .onGeometryChange(for: Bool.self) { $0.size.height > geometry.size.height + 1 } action: { scrolls in
                        // Not from the exercise that is sliding away.
                        if page == model.current?.id { pageScrolls = scrolls }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollDismissesKeyboard(.interactively)
                .id(model.current?.id)
                .transition(ExerciseSlide(width: geometry.size.width, reduceMotion: reduceMotion))
            }
            // The first exercise is simply there; only moving between exercises slides.
            .animation(hasShownExercise ? ExerciseSlide.animation : nil, value: model.current?.id)
        }
        .onChange(of: model.readyToComplete) { _, isDone in
            guard isRedo, isDone else { return }
            if let restartPreview { restartPreview() } else { dismiss() }
        }
        .onChange(of: model.current?.id, initial: true) { _, id in
            if id != nil { hasShownExercise = true }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            ExerciseSessionHeader(
                progress: headerProgress,
                progressBar: $progressBar,
                xpCount: $xpCount,
                xpEarned: model.xpEarned - pointsInFlight,
                xpAvailable: isRedo ? 0 : model.xpAvailable,
                showsCount: isRedo,
                closeLabel: restartPreview == nil ? "Close practice session" : "Restart preview",
                close: {
                    if model.isCompleted {
                        leaveCompletedSession()
                    } else if model.isAbandoned {
                        dismiss()
                    } else if model.isSingleExercise, model.session?.remainingExercises == 0 {
                        // Already answered, so it is saved while the page closes. Offline it is saved next time.
                        Task { _ = await model.finishSingleExercise() }
                        dismiss()
                    } else {
                        confirmingExit = true
                    }
                }
            )
        }
        // Added before the feedback, so the lightning comes out from behind it.
        .overlay {
            if let strike {
                ComboStrikeView(strike: strike, target: CGPoint(
                    x: progressBar.minX + progressBar.width * model.progress, y: progressBar.midY
                ))
                .id(strike.id)
                .transition(.opacity.animation(.easeOut(duration: 0.15)))
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Stacked in depth, so the feedback drops away in front of the next exercise's buttons.
            ZStack(alignment: .bottom) {
                if let feedback = model.feedback, !model.isCompleted, !model.isAbandoned {
                    ExerciseFeedbackView(
                        attempt: feedback,
                        isRedo: isRedo,
                        isContinuing: model.isClosing,
                        bonusXP: isRedo ? nil : model.bonusAnswerXP,
                        bonusCoinHasLeft: bonusReward?.id == feedback.id && bonusReward?.hasDeparted == true,
                        bonusCoinLeft: { coinFlight = BonusCoinFlight(start: $0) },
                        explain: { showingExplanation = model.feedback != nil },
                        continueExercise: continueAfterFeedback
                    )
                    .overlay(alignment: .bottom) {
                        if let strike { ComboButtonSparks().id(strike.id) }
                    }
                    .id(feedback.id)
                    .transition(.move(edge: .bottom))
                    .zIndex(1)
                } else if model.current != nil, !isFlashcard, !model.isCompleted, !model.isAbandoned {
                    ExerciseActionsView(model: model, isFlashcard: false)
                        .padding(.horizontal)
                        .padding(.top, RevioDesign.Spacing.medium)
                        .padding(.bottom, RevioDesign.Spacing.small)
                        .transition(.identity)
                }
            }
            // Not disabled, which would flash every button gray for each request.
            .allowsHitTesting(!model.isLoading)
            .animation(panelAnimation(isAppearing: model.feedback != nil), value: model.feedback?.id)
        }
        // Added after the feedback, so the coin flies in front of everything.
        .overlay {
            if let coinFlight {
                // The brain is at the leading end of the count.
                BonusCoinFlightView(flight: coinFlight, target: CGPoint(x: xpCount.minX + 15, y: xpCount.midY))
            }
        }
        .onChange(of: bonusAnswer) { _, answer in
            guard !reduceMotion, let answer, answer != bonusReward?.id, let points = model.bonusAnswerXP else { return }
            bonusReward = BonusReward(id: answer, points: points)
        }
        .task(id: bonusReward?.id) {
            guard bonusReward != nil else { return }
            try? await Task.sleep(for: .seconds(BonusCoinFlight.wait))
            if !Task.isCancelled { bonusReward?.hasDeparted = true }
        }
        .task(id: bonusReward?.hasDeparted) { await landBonusCoin() }
        .sensoryFeedback(.impact(weight: .light), trigger: bonusReward?.landed) { _, new in (new ?? 0) > 0 }
        .background(RevioDesign.Colors.exerciseSessionBackground.ignoresSafeArea())
        // Plain buttons would otherwise fall back to the app's blue accent.
        .tint(.primary)
        .allowsHitTesting(!isCovered)
        .accessibilityHidden(isCovered)
        .overlay {
            ZStack(alignment: .bottom) {
                if confirmingExit {
                    dimmedPage { confirmingExit = false }

                    PracticeExitConfirmation(
                        keepGoing: { confirmingExit = false },
                        quit: {
                            confirmingExit = false
                            if let restartPreview { restartPreview() } else { dismiss() }
                        }
                    )
                    .transition(ExerciseFeedbackView.appearanceTransition)
                }

                ZStack(alignment: .bottom) {
                    if showingExplanation, let feedback = model.feedback {
                        dimmedPage { showingExplanation = false }

                        AnswerExplanationPanel(
                            attempt: feedback,
                            showsCorrectAnswer: !isMultipleChoice && !isSelectAll,
                            close: { showingExplanation = false },
                            continueExercise: {
                                showingExplanation = false
                                continueAfterFeedback()
                            }
                        )
                        .transition(.move(edge: .bottom))
                    }
                }
                .animation(panelAnimation(isAppearing: showingExplanation), value: showingExplanation)
            }
            .tint(.primary)
            .allowsHitTesting(isCovered)
        }
        .animation(reduceMotion || !isCovered ? nil : ExerciseFeedbackView.appearanceAnimation, value: isCovered)
        // Never leave the page dimmed if the feedback goes away underneath.
        .onChange(of: model.feedback?.id) {
            showingExplanation = false
            if model.feedback != nil { model.startSavingSingleExercise() }
            strike = isRedo ? nil : correctAttempt.flatMap { Combo.isStrike(model.combo) ? ComboStrike(id: $0, count: model.combo) : nil }
        }
        .task(id: strike) {
            guard let current = strike else { return }
            try? await Task.sleep(for: .seconds(ComboStrike.duration))
            if strike == current { withAnimation { strike = nil } }
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: strike) { _, new in new != nil }
        .overlay {
            if showingStreak, let relitWeek, let streak = model.result?.streak {
                StreakRelitView(week: relitWeek, streak: streak) { dismiss() }
                    .transition(.opacity)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar, .tabBar)
        // Closing mid-request must not cancel session creation, which would leave its outcome unknown.
        .onAppear {
            if model.session == nil { countdown?.isWaitingForSession = true }
        }
        .task {
            await Task { await model.load() }.value
            // Still behind the countdown, where a short pause goes unnoticed.
            if model.exercises.contains(where: \.content.usesKeyboard) { KeyboardWarmUp.run() }
            // Also after a failure, so its message is not hidden behind the countdown.
            countdown?.isWaitingForSession = false
        }
        .task(id: model.pending) {
            while model.pending && !Task.isCancelled {
                // Slow down after a failed check instead of stopping, so a brief outage recovers by itself.
                do { try await Task.sleep(for: .seconds(model.error == nil ? 3 : 10)) } catch { return }
                await model.recover()
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await model.refreshQuietly() } } }
        .onChange(of: model.service.auth.hasSession) { _, active in if !active { dismiss() } }
    }

    private var bonusAnswer: UUID? { isRedo || model.bonusAnswerXP == nil ? nil : model.feedback?.id }

    /// Points the header leaves out until the coin brings them.
    private var pointsInFlight: Int {
        guard !reduceMotion else { return 0 }
        // Just graded, and the reward has not been set up yet.
        if let bonusAnswer, bonusAnswer != bonusReward?.id { return model.bonusAnswerXP ?? 0 }
        return bonusReward.map { $0.points - $0.landed } ?? 0
    }

    private func landBonusCoin() async {
        guard let reward = bonusReward, reward.hasDeparted, reward.landed == 0 else { return }
        try? await Task.sleep(for: .seconds(BonusCoinFlight.duration))
        guard !Task.isCancelled else { return }
        coinFlight = nil
        while let reward = bonusReward, reward.landed < reward.points {
            bonusReward?.landed += 1
            try? await Task.sleep(for: .seconds(BonusCoinFlight.pointInterval))
            guard !Task.isCancelled else { return }
        }
    }

    private func continueAfterFeedback() {
        if model.isSingleExercise { return closeSingleExercise() }
        if model.session?.remainingExercises == 0 {
            // The brain leaves with the last question, so there is nowhere to land.
            bonusReward = nil
            coinFlight = nil
        } else if bonusReward?.hasDeparted == false {
            bonusReward?.hasDeparted = true
            // Gives the coin a moment to leave the panel before the panel goes.
            Task {
                try? await Task.sleep(for: .milliseconds(30))
                model.continueAfterFeedback()
            }
            return
        }
        model.continueAfterFeedback()
    }

    /// Goes straight back. If saving fails, the feedback stays with the error so it can be tried again.
    private func closeSingleExercise() {
        Task { if await model.finishSingleExercise() { dismiss() } }
    }

    private func finish() async {
        await model.finish()
        guard model.isCompleted, let result = model.result, result.streak?.extended == true else { return }
        relitWeek = try? await StreakService(auth: model.service.auth).week(containing: result.completed_at)
    }

    /// Goes by way of the streak page once a day. Without a connection it simply leaves.
    private func leaveCompletedSession() {
        guard relitWeek != nil, model.result?.streak != nil else { return dismiss() }
        withAnimation(.easeOut(duration: 0.25)) { showingStreak = true }
    }

    /// Panels spring in and leave in step with the exercise slide.
    private func panelAnimation(isAppearing: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        return isAppearing ? ExerciseFeedbackView.appearanceAnimation : ExerciseSlide.animation
    }

    private func dimmedPage(close: @escaping () -> Void) -> some View {
        Color.black.opacity(0.4)
            .ignoresSafeArea()
            .onTapGesture(perform: close)
            .accessibilityHidden(true)
            .transition(.opacity)
    }

    /// Keeps an exercise showing its own answer while it slides away, after the model has moved on.
    private func answer<Value>(_ keyPath: ReferenceWritableKeyPath<PracticeSessionModel, Value>,
                               for exercise: Exercise) -> Binding<Value> {
        let model = model
        let lastValue = model[keyPath: keyPath]
        return Binding(
            get: { model.current?.id == exercise.id ? model[keyPath: keyPath] : lastValue },
            set: { if model.current?.id == exercise.id { model[keyPath: keyPath] = $0 } }
        )
    }

    private var usesAnswerBoxes: Bool {
        switch model.current?.content {
        case .multipleChoice, .selectAll, .ordering, .matching, .wordTiles, .multiBlank, .activeRecall: true
        default: false
        }
    }

    /// Exercises with one blank show a title of their own, because their question may only repeat the sentence.
    private var hasOwnTitle: Bool {
        switch model.current?.content {
        case .fillInBlank, .wordPieces: true
        default: false
        }
    }

    private var isMultipleChoice: Bool {
        if case .multipleChoice? = model.current?.content { return true }
        return false
    }

    private var isSelectAll: Bool {
        if case .selectAll? = model.current?.content { return true }
        return false
    }

    private var typesInBlanks: Bool {
        switch model.current?.content {
        case .fillInBlank, .multiBlank: true
        default: false
        }
    }

    /// Without the accepted answers, only a fully correct text says how each blank was graded.
    private func typedBlankResults(count: Int) -> [Bool]? {
        guard let feedback = model.feedback else { return nil }
        return feedback.correct_answer?.blankResults(for: model.listAnswer)
            ?? (feedback.isFullyCorrect ? Array(repeating: true, count: count) : nil)
    }

    private var isFlashcard: Bool {
        model.current?.exercise_type == "flashcard"
    }

    private var correctAttempt: UUID? {
        model.feedback.flatMap { $0.isFullyCorrect ? $0.id : nil }
    }

    private var headerProgress: ExerciseProgressView? {
        guard model.current != nil, !model.isCompleted, !model.isAbandoned else { return nil }
        return ExerciseProgressView(
            progress: model.progress,
            currentNumber: model.index + 1,
            totalCount: model.exercises.count,
            combo: isRedo ? 0 : model.combo,
            correctAttempt: correctAttempt,
            isRedo: isRedo
        )
    }

    @ViewBuilder private func exerciseContent(_ exercise: Exercise) -> some View {
        let answerText = answer(\.answer, for: exercise)
        switch exercise.content {
        case .multipleChoice(let options):
            MultipleChoiceExerciseView(
                options: options,
                answer: answerText,
                correctOption: model.feedback?.correct_answer?.option_id,
                isIncorrect: model.feedback?.is_correct == false
            )
            .disabled(model.inputLocked)
        case .selectAll(let options):
            SelectAllExerciseView(
                options: options,
                answer: answer(\.listAnswer, for: exercise),
                correctOptions: model.feedback?.correct_answer?.option_ids
            )
            .disabled(model.inputLocked)
        case .flashcard:
            FlashcardExerciseView(answer: model.row?.correct_answer?.displayText, explanation: model.row?.explanation,
                revealed: model.row?.revealed_at != nil, busy: model.isLoading || model.inputLocked,
                reveal: { Task { await model.reveal() } }, rate: { rating in Task { await model.submit(rating: rating) } })
        case .fillInBlank(let sentence):
            FillInBlankExerciseView(
                question: exercise.asksQuestion ? exercise.question : nil,
                sentence: sentence,
                answer: answerText,
                isCorrect: model.feedback?.is_correct,
                isLocked: model.inputLocked,
                isCovered: isCovered || countdown?.isCovering == true,
                keepsKeyboard: { typesInBlanks }
            )
        case .wordPieces(let sentence, let pieces, let separator):
            WordPiecesExerciseView(
                question: exercise.asksQuestion ? exercise.question : nil,
                sentence: sentence,
                pieces: pieces,
                separator: separator,
                answer: answer(\.listAnswer, for: exercise),
                isCorrect: model.feedback?.is_correct
            )
            .disabled(model.inputLocked)
        case .activeRecall:
            ActiveRecallExerciseView(question: exercise.question, answer: answerText,
                                     isLocked: model.inputLocked, isCovered: isCovered, attempt: model.feedback)
        case .ordering(let items):
            OrderingExerciseView(
                items: items,
                answer: answer(\.listAnswer, for: exercise),
                correctOrder: model.feedback?.correct_answer?.item_ids,
                dragsByHandleOnly: pageScrolls
            )
            .disabled(model.inputLocked)
        case .wordTiles(let segments, let words):
            WordTilesExerciseView(
                segments: segments,
                words: words,
                answer: answer(\.listAnswer, for: exercise),
                results: model.feedback?.correct_answer?.blankResults(for: model.listAnswer)
            )
            .disabled(model.inputLocked)
        case .matching(let left, let right):
            MatchingExerciseView(
                left: left,
                right: right,
                answer: answer(\.listAnswer, for: exercise),
                correctOrder: model.feedback?.correct_answer?.right_ids,
                dragsByHandleOnly: pageScrolls
            )
            .disabled(model.inputLocked)
        case .multiBlank(let segments):
            MultiBlankExerciseView(
                segments: segments,
                answer: answer(\.listAnswer, for: exercise),
                results: typedBlankResults(count: segments.count - 1),
                isLocked: model.inputLocked,
                isCovered: isCovered || countdown?.isCovering == true,
                keepsKeyboard: { typesInBlanks }
            )
        case .unsupported, .invalid: Text("This exercise cannot be displayed. You can skip it.")
        }
    }
}

private struct ExerciseSessionHeader: View {
    let progress: ExerciseProgressView?
    @Binding var progressBar: CGRect
    @Binding var xpCount: CGRect
    let xpEarned: Int
    let xpAvailable: Int
    /// "1/3" in place of the XP.
    let showsCount: Bool
    let closeLabel: LocalizedStringKey
    let close: () -> Void

    private let buttonSize = RevioDesign.Size.controlMinHeight
    private let closeIconSize: CGFloat = 16

    var body: some View {
        HStack(spacing: RevioDesign.Spacing.medium) {
            if let progress {
                progress
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { progressBar = $0 }
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .padding(.leading, closeIconSize + RevioDesign.Spacing.medium)

                if xpAvailable > 0 {
                    XPCount(count: xpEarned, fill: Double(xpEarned) / Double(xpAvailable), brainHeight: 26)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { xpCount = $0 }
                } else if showsCount {
                    Text("\(progress.currentNumber)/\(progress.totalCount)")
                        .font(.custom("Sansation-Bold", size: 16, relativeTo: .subheadline))
                        .foregroundStyle(RevioDesign.Colors.textSecondary)
                        .fixedSize()
                        // The bar already reads this out.
                        .accessibilityHidden(true)
                }
            } else {
                Spacer(minLength: 0)
            }
        }
        .frame(minHeight: buttonSize)
        .overlay(alignment: .leading) {
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: closeIconSize, weight: .semibold))
                    .foregroundStyle(RevioDesign.Colors.textSecondary)
                    .frame(width: buttonSize, height: buttonSize, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(RevioPlainButtonStyle())
            .accessibilityLabel(Text(closeLabel))
            .accessibilitySortPriority(1)
        }
        .padding(.horizontal)
        .padding(.vertical, RevioDesign.Spacing.xSmall)
        .background(RevioDesign.Colors.exerciseSessionBackground)
    }
}
