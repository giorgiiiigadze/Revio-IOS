import XCTest
@testable import RevioCore

@MainActor
final class PracticeTests: XCTestCase {
    func row(_ type: String, _ content: String, id: UUID = UUID()) -> String {
        "{\"id\":\"\(id)\",\"concept_id\":\"\(UUID())\",\"exercise_type\":\"\(type)\",\"question\":\"Question?\",\"difficulty\":\"easy\",\"content\":\(content)}"
    }
    func decode(_ type: String, _ content: String) throws -> Exercise {
        try JSONDecoder().decode(Exercise.self, from: Data(row(type, content).utf8))
    }
    func testContentDecodingAndMalformedData() throws {
        XCTAssertEqual(try decode("flashcard", "{}").content, .flashcard)
        XCTAssertEqual(try decode("active_recall", "{}").content, .activeRecall)
        XCTAssertEqual(try decode("fill_in_blank", #"{"sentence":"A {{blank}} B"}"#).content, .fillInBlank("A {{blank}} B"))
        let options = #"{"options":[{"id":"a","text":"A"},{"id":"b","text":"B"},{"id":"c","text":"C"},{"id":"d","text":"D"}]}"#
        if case .multipleChoice(let values) = try decode("multiple_choice", options).content { XCTAssertEqual(values.count, 4) } else { XCTFail() }
        XCTAssertEqual(try decode("multiple_choice", "{}").content, .invalid)
        XCTAssertEqual(try decode("fill_in_blank", #"{"sentence":"No blank"}"#).content, .invalid)
        XCTAssertEqual(try decode("future", "null").content, .unsupported("future"))
        XCTAssertThrowsError(try JSONDecoder().decode(Exercise.self, from: Data("{}".utf8)))
    }
    func testWordPiecesFallBackToTypingAndSubmitText() throws {
        func blank(_ pieces: String, _ separator: String = #", "piece_separator": """#) throws -> ExerciseContent {
            try decode("fill_in_blank", #"{"sentence": "A {{blank}} B", "pieces": "# + pieces + separator + "}").content
        }
        let word = try blank(#"["phyll", "gen", "chlo", "ro"]"#)
        XCTAssertEqual(word, .wordPieces(sentence: "A {{blank}} B", pieces: ["phyll", "gen", "chlo", "ro"], separator: ""))
        XCTAssertEqual(word.listPayload(["chlo", "ro", "phyll"]), ["text": .text("chlorophyll")])
        XCTAssertNil(word.listPayload([]))
        XCTAssertNil(word.listPayload(["chlo", "chlo"]))
        XCTAssertNil(word.listPayload(["other"]))
        let phrase = try blank(#"["energy", "light"]"#, #", "piece_separator": " ""#)
        XCTAssertEqual(phrase.listPayload(["light", "energy"]), ["text": .text("light energy")])

        for unusable in ["[]", "null", #"["a", "a"]"#, #"["a", ""]"#] {
            XCTAssertEqual(try blank(unusable), .fillInBlank("A {{blank}} B"))
        }
        XCTAssertEqual(try blank(#"["a", "b"]"#, ""), .fillInBlank("A {{blank}} B"))
    }
    func testSourceConceptPaginationAndSession() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let service = ExerciseService(auth: auth), id = UUID()
        var calls = 0
        Stub.handler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-access")
            calls += 1
            if calls == 1 { XCTAssertNil(request.url!.query) }
            let next = calls == 1 ? "\"\(auth.baseURL)/api/sources/\(id)/exercises/?page=2\"" : "null"
            return (200, "{\"count\":2,\"next\":\(next),\"results\":[\(self.row("active_recall", "{}"))]}")
        }
        let fetched = try await service.exercises(.source(id))
        XCTAssertEqual(fetched.count, 2)
        Stub.handler = { request in
            XCTAssertTrue(request.url!.path.contains("/concepts/"))
            return (200, "{\"count\":2,\"next\":null,\"results\":[\(self.row("active_recall", "{}")),\(self.row("flashcard", "{}"))]}")
        }
    }
    func testPaginationFailureAndRecovery() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let service = ExerciseService(auth: auth)
        var calls = 0
        Stub.handler = { _ in
            calls += 1
            if calls == 2 { throw URLError(.networkConnectionLost) }
            return (200, "{\"count\":2,\"next\":\"\(auth.baseURL)/api/sources/?page=2\",\"results\":[\(self.row("active_recall", "{}"))]}")
        }
        do { _ = try await service.exercises(.source(UUID())); XCTFail() } catch {}
        Stub.handler = { _ in (200, #"{"count":0,"next":null,"results":[]}"#) }
        let result = try await service.exercises(.source(UUID()))
        XCTAssertTrue(result.isEmpty)
    }
    func testGenerationRetryChecksStatusAndDoesNotReprocessKnowledge() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let id = UUID(), service = ExerciseService(auth: auth)
        var posts = 0
        Stub.handler = { request in
            if request.httpMethod == "POST" {
                XCTAssertTrue(URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path.hasSuffix("/exercises/generate/")); posts += 1
                return (200, "{}")
            }
            return (200, "{\"id\":\"\(id)\",\"title\":\"\",\"source_type\":\"text\",\"status\":\"failed\",\"knowledge_generated\":true,\"exercise_status\":\"failed\"}")
        }
        try await service.retryGeneration(id); XCTAssertEqual(posts, 1)
        Stub.handler = { _ in (200, "{\"id\":\"\(id)\",\"title\":\"\",\"source_type\":\"text\",\"status\":\"completed\",\"knowledge_generated\":true,\"exercise_status\":\"completed\"}") }
        do { try await service.retryGeneration(id); XCTFail() } catch {}
    }
    func testRefreshRateLimitAndDetailRetrieval() async throws {
        let (auth, _) = try await WorkflowTests().make()
        let service = ExerciseService(auth: auth)
        var refreshed = false
        Stub.handler = { request in
            if request.url!.path.contains("token/refresh") {
                refreshed = true
                return (200, #"{"access":"new-access","refresh":"new-refresh"}"#)
            }
            if request.value(forHTTPHeaderField: "Authorization") == "Bearer test-access" { return (401, "{}") }
            return (200, self.row("flashcard", "{}"))
        }
        let exercise = try await service.exercise(UUID())
        XCTAssertTrue(refreshed); XCTAssertEqual(exercise.content, .flashcard)
        Stub.handler = { _ in (429, "{}") }
        do { _ = try await service.exercises(.source(UUID())); XCTFail() }
        catch let error as APIError { XCTAssertEqual(error.status, 429) }
    }

    func testExerciseRoutesUseDjangoCompatibleLowercaseUUIDs() async throws {
        let id = UUID(uuidString: "ABCDEFAB-ABCD-ABCD-ABCD-ABCDEFABCDEF")!
        let text = id.uuidString.lowercased()
        XCTAssertEqual(PracticeTarget.source(id).path, "sources/\(text)/exercises/")
        XCTAssertEqual(PracticeTarget.concept(id).path, "concepts/\(text)/exercises/")
        let (auth, _) = try await WorkflowTests().make()
        Stub.handler = { request in
            XCTAssertEqual(URLComponents(url: request.url!, resolvingAgainstBaseURL: true)!.path, "/api/exercises/\(text)/")
            return (200, self.row("flashcard", "{}"))
        }
        _ = try await ExerciseService(auth: auth).exercise(id)
    }

    /// Keeps every exercise preview working: each sample must be displayable and accept its right answer.
    func testEveryExercisePreviewAcceptsItsCorrectAnswer() async throws {
        for kind in PracticeSessionPreview.Kind.allCases {
            let sample = PracticeSessionPreview(only: kind)
            let model = PracticeSessionModel(auth: sample.makeAuth(), launch: .practice(.concept(sample.conceptID)))
            await model.load()
            XCTAssertEqual(model.exercises.count, 1, "\(kind)")
            XCTAssertFalse(model.isBonus)
            switch kind {
            case .multipleChoice: model.answer = "b"
            case .selectAll: model.listAnswer = ["d", "a", "c"]
            case .typedBlank: model.answer = "Chloroplast"
            case .wordPieces: model.listAnswer = ["chlo", "ro", "phyll"]
            case .wordTiles: model.listAnswer = ["carbon dioxide", "water", "glucose"]
            case .multiBlank: model.listAnswer = ["Carbon dioxide", "water"]
            case .matching: model.listAnswer = ["r2", "r3", "r1"]
            case .ordering: model.listAnswer = ["b", "c", "a"]
            case .activeRecall: model.answer = "Glucose and oxygen"
            case .flashcard: await model.reveal()
            }
            await model.submit(rating: kind == .flashcard ? .good : nil)
            XCTAssertEqual(model.feedback?.is_correct, kind == .flashcard ? nil : true, "\(kind)")
            model.continueAfterFeedback()
            await model.finish()
            XCTAssertTrue(model.isCompleted, "\(kind)")
        }
    }

    func testRedoPreviewAsksItsMistakesInOrderWithoutABonus() async throws {
        let sample = PracticeSessionPreview(mistakes: [.typedBlank, .multipleChoice, .selectAll])
        let model = PracticeSessionModel(auth: sample.makeAuth(), launch: .practice(.concept(sample.conceptID)))
        await model.load()
        XCTAssertEqual(model.exercises.map(\.exercise_type), ["fill_in_blank", "multiple_choice", "select_all"])
        for _ in 0..<3 {
            XCTAssertFalse(model.isBonus)
            XCTAssertFalse(model.readyToComplete)
            await model.skip()
        }
        XCTAssertTrue(model.readyToComplete)
    }

    func testSelectAllMarksRightWrongAndMissedOptionsOnceGraded() async throws {
        let sample = PracticeSessionPreview(only: .selectAll)
        let model = PracticeSessionModel(auth: sample.makeAuth(), launch: .practice(.concept(sample.conceptID)))
        await model.load()
        model.listAnswer = ["b", "a"]
        func marks() -> [OptionMark] {
            ["a", "b", "c", "d"].map {
                OptionMark($0, picked: model.listAnswer, correct: model.feedback?.correct_answer?.option_ids)
            }
        }
        XCTAssertEqual(marks(), [.picked, .picked, .unpicked, .unpicked])
        await model.submit()
        XCTAssertEqual(model.feedback?.is_correct, false)
        XCTAssertEqual(marks(), [.right, .wrong, .missed, .missed])
        XCTAssertEqual(OptionMark("e", picked: ["a"], correct: ["a"]), .unpicked)
    }

    func testADraggedTileTakesTheNearestPlace() {
        let order = ["a", "b", "c"]
        // The middle tile has two lines of text. The places for "a" are at 0, 108 and 178.
        let heights: [String: CGFloat] = ["a": 62, "b": 100, "c": 62]
        func moving(_ id: String, to top: CGFloat) -> [String] {
            TileOrder.moving(id, to: top, in: order, heights: heights, spacing: 8)
        }
        XCTAssertEqual(moving("a", to: -40), order)
        XCTAssertEqual(moving("a", to: 53), order)
        XCTAssertEqual(moving("a", to: 55), ["b", "a", "c"])
        XCTAssertEqual(moving("a", to: 144), ["b", "c", "a"])
        XCTAssertEqual(moving("a", to: 900), ["b", "c", "a"])
        XCTAssertEqual(moving("c", to: 0), ["c", "a", "b"])
        XCTAssertEqual(moving("x", to: 0), order)
        XCTAssertEqual(TileOrder.top(of: 2, heights: [62, 100, 62], spacing: 8), 178)
    }

    func testWordTilesNeedAWordInEveryBlankAndMarkEachOne() async throws {
        let sample = PracticeSessionPreview(only: .wordTiles)
        let model = PracticeSessionModel(auth: sample.makeAuth(), launch: .practice(.concept(sample.conceptID)))
        await model.load()
        XCTAssertEqual(model.listAnswer, ["", "", ""])
        model.listAnswer = ["carbon dioxide", "", "oxygen"]
        XCTAssertFalse(model.canContinue)
        model.listAnswer = ["carbon dioxide", "water", "oxygen"]
        XCTAssertTrue(model.canContinue)
        await model.submit()
        XCTAssertEqual(model.feedback?.is_correct, false)
        XCTAssertEqual(model.feedback?.correct_answer?.blankResults(for: model.listAnswer), [true, true, false])
        XCTAssertNil(model.feedback?.correct_answer?.blankResults(for: ["water"]))
    }

    func testBlanksCompareLikeTheServer() {
        XCTAssertTrue(BlankReference(accepted_answers: ["Carbon  dioxide"]).accepts(" carbon dioxide"))
        XCTAssertFalse(BlankReference(accepted_answers: ["CO2"], case_sensitive: true).accepts("co2"))
    }

    func testBlanksAreTypedWithoutEnoughUsableWords() throws {
        func content(_ words: [String]?) throws -> ExerciseContent {
            var content: [String: Any] = ["segments": ["A ", " and ", "."]]
            content["words"] = words
            let json: [String: Any] = ["id": UUID().uuidString, "concept_id": UUID().uuidString, "exercise_type": "multi_blank",
                                       "question": "Fill in every blank.", "difficulty": "easy", "content": content]
            return try JSONDecoder().decode(Exercise.self, from: JSONSerialization.data(withJSONObject: json)).content
        }
        let typed = ExerciseContent.multiBlank(["A ", " and ", "."])
        XCTAssertEqual(try content(["x", "y", "z"]), .wordTiles(segments: ["A ", " and ", "."], words: ["x", "y", "z"]))
        XCTAssertEqual(try content(nil), typed)
        XCTAssertEqual(try content(["x"]), typed)
        XCTAssertEqual(try content(["x", "x", "y"]), typed)
        XCTAssertEqual(try content(["x", "y", " "]), typed)
    }

    func testPassageKeepsPunctuationWithItsBlank() {
        XCTAssertEqual(BlankPassage.units(["A value of ", ", (", ") ends", ""]), [
            [.text("A")], [.text("value")], [.text("of")], [.blank(0), .text(",")],
            [.text("("), .blank(1), .text(")")], [.text("ends"), .blank(2)]
        ])
        XCTAssertEqual(BlankPassage.units(["", " ", ""]), [[.blank(0)], [.blank(1)]])
        XCTAssertEqual(BlankPassage.nextEmpty(after: 1, in: ["", "x", ""]), 2)
        XCTAssertEqual(BlankPassage.nextEmpty(after: 2, in: ["", "x", "y"]), 0)
        XCTAssertNil(BlankPassage.nextEmpty(after: 0, in: ["x"]))
    }

    func testPlacingADescriptionOnACard() {
        func placing(_ id: String, on card: Int?, in answer: [String]) -> [String] {
            MatchingAnswer.placing(id, on: card, in: answer)
        }
        XCTAssertEqual(placing("a", on: 1, in: ["", "", ""]), ["", "a", ""])
        // Moves to an empty card, swaps with another description, or stays.
        XCTAssertEqual(placing("a", on: 2, in: ["a", "b", ""]), ["", "b", "a"])
        XCTAssertEqual(placing("a", on: 1, in: ["a", "b", ""]), ["b", "a", ""])
        XCTAssertEqual(placing("a", on: 0, in: ["a", "b", ""]), ["a", "b", ""])
        // From below, the one that was there goes back down.
        XCTAssertEqual(placing("c", on: 0, in: ["a", "b", ""]), ["c", "b", ""])
        XCTAssertEqual(placing("a", on: nil, in: ["a", "b", ""]), ["", "b", ""])
        XCTAssertEqual(placing("c", on: nil, in: ["a", "b", ""]), ["a", "b", ""])
    }

    func testMatchingStartsEmptyAndNeedsEveryCardFilled() async throws {
        let sample = PracticeSessionPreview(only: .matching)
        let model = PracticeSessionModel(auth: sample.makeAuth(), launch: .practice(.concept(sample.conceptID)))
        await model.load()
        XCTAssertEqual(model.listAnswer, ["", "", ""])
        model.listAnswer = ["r1", "", "r3"]
        XCTAssertFalse(model.canContinue)
        model.listAnswer = ["r1", "r2", "r3"]
        XCTAssertTrue(model.canContinue)
        await model.submit()
        XCTAssertEqual(model.feedback?.is_correct, false)
        XCTAssertEqual(model.feedback?.correct_answer?.right_ids, ["r2", "r3", "r1"])
    }

    func testAGradedOrderComesWithTheRightOrder() async throws {
        let sample = PracticeSessionPreview(only: .ordering)
        let model = PracticeSessionModel(auth: sample.makeAuth(), launch: .practice(.concept(sample.conceptID)))
        await model.load()
        XCTAssertEqual(model.listAnswer, ["a", "b", "c"])
        await model.submit()
        XCTAssertEqual(model.feedback?.is_correct, false)
        XCTAssertEqual(model.feedback?.correct_answer?.item_ids, ["b", "c", "a"])
    }

    func testOnlyARealQuestionCanReplaceTheSentence() throws {
        func exercise(_ question: String) throws -> Exercise {
            let json: [String: Any] = ["id": UUID().uuidString, "concept_id": UUID().uuidString, "exercise_type": "fill_in_blank",
                                       "question": question, "difficulty": "easy", "content": ["sentence": "A {{blank}} B"]]
            return try JSONDecoder().decode(Exercise.self, from: JSONSerialization.data(withJSONObject: json))
        }
        XCTAssertTrue(try exercise("What captures light? ").asksQuestion)
        XCTAssertFalse(try exercise("Complete the sentence.").asksQuestion)
    }
}
