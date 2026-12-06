import XCTest
@testable import OneWordAtATime

final class QuizModelsTests: XCTestCase {

    // A deterministic generator so planning is reproducible in tests.
    private struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64
        init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    private func question(set: Int, pos: QuizQuestion.Position, correct: Int = 0) -> QuizQuestion {
        QuizQuestion(
            id: "s\(set)-\(pos.rawValue)", set: set, position: pos,
            question: "Q \(set) \(pos.rawValue)?",
            answers: ["A\(set)", "B\(set)", "C\(set)", "D\(set)"],
            correctIndex: correct, quote: "quote \(set)", recap: "recap \(set)"
        )
    }

    private func file(sets: Int, id: String = "built-in-sample") -> QuizFile {
        var qs: [QuizQuestion] = []
        for s in 1...sets {
            qs.append(question(set: s, pos: .beginning, correct: 0))
            qs.append(question(set: s, pos: .middle, correct: 1))
            qs.append(question(set: s, pos: .end, correct: 2))
        }
        return QuizFile(catalogItemId: id, contentVersion: 1, questions: qs)
    }

    func testAvailableLengthsScaleWithCompleteSets() {
        XCTAssertEqual(QuizPlanner.availableLengths(for: file(sets: 1)), [.three])
        XCTAssertEqual(QuizPlanner.availableLengths(for: file(sets: 2)), [.three, .six])
        XCTAssertEqual(QuizPlanner.availableLengths(for: file(sets: 3)), [.three, .six, .nine])
    }

    func testIncompleteSetIsNotOffered() {
        // A set missing its "end" question is not a complete set.
        let qs = [question(set: 1, pos: .beginning), question(set: 1, pos: .middle)]
        let f = QuizFile(catalogItemId: "x", contentVersion: 1, questions: qs)
        XCTAssertEqual(QuizPlanner.availableLengths(for: f), [])
        XCTAssertEqual(QuizPlanner.completeSets(in: f), [])
    }

    func testPlanSixPicksTwoSetsOrderedAndKeepsCorrectAnswer() {
        var rng = SeededGenerator(seed: 42)
        let f = file(sets: 3)
        let plan = QuizPlanner.plan(file: f, length: .six, lastSetsShown: [], using: &rng)
        XCTAssertEqual(plan.sets.count, 2)
        XCTAssertEqual(plan.questions.count, 6)
        // Ordered beginning, then middle, then end.
        let positions = plan.questions.map { $0.source.position }
        XCTAssertEqual(positions, positions.sorted())
        // After shuffling, each presented correctIndex still points at the source's correct answer.
        for presented in plan.questions {
            let expected = presented.source.answers[presented.source.correctIndex]
            XCTAssertEqual(presented.answers[presented.correctIndex], expected)
            XCTAssertEqual(Set(presented.answers), Set(presented.source.answers))
        }
    }

    func testTryOtherPrefersSetsNotShownLast() {
        var rng = SeededGenerator(seed: 7)
        let f = file(sets: 3)
        // Length three needs one set; set 1 was just shown, so a fresh set is chosen.
        let plan = QuizPlanner.plan(file: f, length: .three, lastSetsShown: [1], using: &rng)
        XCTAssertEqual(plan.sets.count, 1)
        XCTAssertNotEqual(plan.sets.first, 1)
    }

    func testAttemptScoring() {
        var rng = SeededGenerator(seed: 1)
        let f = file(sets: 1)
        let plan = QuizPlanner.plan(file: f, length: .three, lastSetsShown: [], using: &rng)
        var attempt = QuizAttempt(questions: plan.questions)
        XCTAssertEqual(attempt.total, 3)
        // Answer the first correctly, the next wrong, then advance and answer correct.
        attempt.pick(attempt.current.correctIndex)
        XCTAssertTrue(attempt.isAnswered)
        attempt.advance()
        let wrong = (attempt.current.correctIndex + 1) % 4
        attempt.pick(wrong)
        attempt.advance()
        attempt.pick(attempt.current.correctIndex)
        XCTAssertEqual(attempt.correctCount, 2)
        XCTAssertEqual(attempt.score, 2.0 / 3.0, accuracy: 0.0001)
        XCTAssertTrue(attempt.isLast)
    }

    func testPickIsIgnoredAfterFirstTap() {
        var attempt = QuizAttempt(questions: [
            PresentedQuestion(id: "a", source: question(set: 1, pos: .beginning), answers: ["A", "B", "C", "D"], correctIndex: 0)
        ])
        attempt.pick(0)
        attempt.pick(1) // ignored
        XCTAssertEqual(attempt.picks[0], 0)
    }

    func testSingleSetOffersNoOtherQuestions() {
        // A sonnet-style file has one set; a length-three quiz uses it all, so "Try other
        // questions" has nothing fresh to show (completeSets count == setsNeeded).
        let f = file(sets: 1)
        XCTAssertFalse(QuizPlanner.completeSets(in: f).count > QuizLength.three.setsNeeded)
        // A three-set file at length three does have other sets to offer.
        let big = file(sets: 3)
        XCTAssertTrue(QuizPlanner.completeSets(in: big).count > QuizLength.three.setsNeeded)
    }

    func testHeadlineThresholds() {
        XCTAssertEqual(QuizCopy.headline(score: 1.0), "All of it stayed.")
        XCTAssertEqual(QuizCopy.headline(score: 0.5), "Most of it stayed.")
        XCTAssertEqual(QuizCopy.headline(score: 0.49), "Worth a second read.")
    }

    @MainActor
    func testRepositoryResolvesByContentKeyAndVersion() {
        let repo = QuizRepository(files: [file(sets: 2, id: "demo-piece")])
        let key = ContentKey.builtIn("demo-piece")
        XCTAssertEqual(repo.availableLengths(forContentKey: key, contentVersion: 1), [.three, .six])
        XCTAssertTrue(repo.hasQuiz(forContentKey: key, contentVersion: 1))
        // Version mismatch hides it.
        XCTAssertFalse(repo.hasQuiz(forContentKey: key, contentVersion: 2))
        // User texts never have a quiz.
        XCTAssertFalse(repo.hasQuiz(forContentKey: ContentKey.user(UUID()), contentVersion: 1))
    }
}
