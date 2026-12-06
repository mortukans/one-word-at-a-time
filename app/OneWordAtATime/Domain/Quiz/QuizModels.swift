// QuizModels.swift — data and selection logic for "What was it about?".
// Pure Swift, no UI. Covered by QuizModelsTests. See docs/QUIZ_FEATURE_SPEC.md.

import Foundation

/// One bundled quiz file: Resources/Content/quizzes/<catalogItemId>.quiz.json.
struct QuizFile: Codable, Equatable {
    let catalogItemId: String
    let contentVersion: Int
    let questions: [QuizQuestion]
}

struct QuizQuestion: Codable, Identifiable, Equatable, Hashable {
    enum Position: String, Codable, Comparable {
        case beginning, middle, end
        private var rank: Int { self == .beginning ? 0 : self == .middle ? 1 : 2 }
        static func < (a: Position, b: Position) -> Bool { a.rank < b.rank }
    }
    let id: String
    let set: Int            // 1...3
    let position: Position
    let question: String
    let answers: [String]   // exactly 4, index 0...3
    let correctIndex: Int
    let quote: String
    let recap: String
}

enum QuizLength: Int, CaseIterable, Codable {
    case three = 3, six = 6, nine = 9
    var setsNeeded: Int { rawValue / 3 }
}

/// A question as presented: answers shuffled, correct answer tracked.
struct PresentedQuestion: Identifiable, Equatable {
    let id: String
    let source: QuizQuestion
    let answers: [String]
    let correctIndex: Int
}

/// Per-text quiz history. Stored in library.json, keyed by content key.
struct QuizRecord: Codable, Equatable, Hashable {
    var bestCorrect: Int
    var bestTotal: Int
    var lastCorrect: Int
    var lastTotal: Int
    var lastLength: QuizLength
    var lastSetsShown: [Int]
    var lastTakenAt: Date

    /// Best score as a fraction, 0...1.
    var bestFraction: Double {
        bestTotal > 0 ? Double(bestCorrect) / Double(bestTotal) : 0
    }
}

enum QuizPlanner {
    /// Lengths this text can offer. Empty means: hide the button.
    static func availableLengths(for file: QuizFile) -> [QuizLength] {
        let complete = completeSets(in: file).count
        return QuizLength.allCases.filter { $0.setsNeeded <= complete }
    }

    /// Sets that have a beginning, a middle and an end question.
    static func completeSets(in file: QuizFile) -> [Int] {
        Dictionary(grouping: file.questions, by: \.set)
            .filter { Set($0.value.map(\.position)).count == 3 && $0.value.count == 3 }
            .keys.sorted()
    }

    /// Picks sets not shown last time first, then builds the presented questions in text order.
    static func plan<G: RandomNumberGenerator>(
        file: QuizFile, length: QuizLength, lastSetsShown: [Int], using rng: inout G
    ) -> (sets: [Int], questions: [PresentedQuestion]) {
        let all = completeSets(in: file)
        let fresh = all.filter { !lastSetsShown.contains($0) }.shuffled(using: &rng)
        let stale = all.filter { lastSetsShown.contains($0) }.shuffled(using: &rng)
        let chosen = Array((fresh + stale).prefix(length.setsNeeded)).sorted()

        let ordered = file.questions
            .filter { chosen.contains($0.set) }
            .sorted { ($0.position, $0.set) < ($1.position, $1.set) }

        let presented = ordered.map { q -> PresentedQuestion in
            let order = Array(q.answers.indices).shuffled(using: &rng)
            return PresentedQuestion(
                id: q.id, source: q,
                answers: order.map { q.answers[$0] },
                correctIndex: order.firstIndex(of: q.correctIndex) ?? 0)
        }
        return (chosen, presented)
    }
}

/// One attempt, held in memory until the result screen.
struct QuizAttempt {
    let questions: [PresentedQuestion]
    private(set) var picks: [Int?]
    private(set) var index = 0

    init(questions: [PresentedQuestion]) {
        self.questions = questions
        self.picks = Array(repeating: nil, count: questions.count)
    }

    var current: PresentedQuestion { questions[index] }
    var isAnswered: Bool { picks[index] != nil }
    var isLast: Bool { index == questions.count - 1 }
    var correctCount: Int { zip(questions, picks).filter { $0.1 == $0.0.correctIndex }.count }
    var total: Int { questions.count }
    /// 0...1, drives the tide and the result pool.
    var score: Double { questions.isEmpty ? 0 : Double(correctCount) / Double(questions.count) }

    /// One tap commits; a second tap on the same question is ignored.
    mutating func pick(_ answer: Int) {
        guard picks[index] == nil, current.answers.indices.contains(answer) else { return }
        picks[index] = answer
    }

    mutating func advance() {
        guard isAnswered, !isLast else { return }
        index += 1
    }

    func wasCorrect(_ i: Int) -> Bool? { picks[i].map { $0 == questions[i].correctIndex } }
}

enum QuizCopy {
    /// Headline with the last word italicised by TideHeadline. Returns one English string;
    /// callers pass it through `loc(...)`.
    static func headline(score: Double) -> String {
        if score >= 1 { return "All of it stayed." }
        if score >= 0.5 { return "Most of it stayed." }
        return "Worth a second read."
    }
}
