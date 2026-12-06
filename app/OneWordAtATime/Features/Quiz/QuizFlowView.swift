// QuizFlowView.swift — "What was it about?" (boards Q1–Q4).
//
// A full-screen cover presented from the reader's completion screen. Three phases:
//   choose length → question (× N, each with feedback) → result.
// Optional, untimed, private. Closing mid-quiz discards the attempt without saving.
// All copy goes through `loc(...)`; colours, spacing and motion are Tide tokens.

import SwiftUI

struct QuizFlowView: View {
    let quizFile: QuizFile
    let pieceTitle: String
    let contentKey: String
    let wpm: Int
    /// Restart the text from the beginning (dismisses the quiz too).
    let onReadAgain: () -> Void
    /// Leave the reader entirely.
    let onBackToLibrary: () -> Void
    /// Dismiss the quiz back to the completion screen.
    let onClose: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(Localization.self) private var loc
    @Environment(\.tide) private var tide

    private enum Phase: Equatable { case choose, questions, result }

    @State private var phase: Phase = .choose
    @State private var attempt: QuizAttempt? = nil
    @State private var chosenSets: [Int] = []
    @State private var chosenLength: QuizLength = .three
    @State private var recordSaved: Bool = false

    private var availableLengths: [QuizLength] {
        QuizPlanner.availableLengths(for: quizFile)
    }

    var body: some View {
        ZStack {
            // House water, rising with the number of correct answers (flat on the choose screen).
            TideView(progress: waterProgress, wpm: wpm, isAnimating: false)
                .accessibilityHidden(true)
                .animation(TideMotion.tideRise, value: waterProgress)
            content
        }
        .background(tide.background)
    }

    private var waterProgress: Double {
        switch phase {
        case .choose: return 0
        case .questions, .result: return attempt?.score ?? 0
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .choose:
            QuizChooseLengthView(
                pieceTitle: pieceTitle,
                lengths: availableLengths,
                initialLength: initialLength,
                onBegin: { length in begin(length) },
                onClose: onClose
            )
        case .questions:
            if let current = attempt {
                QuizQuestionView(
                    attempt: current,
                    onPick: { index in pick(index) },
                    onNext: { next() },
                    onClose: onClose
                )
            }
        case .result:
            if let finished = attempt {
                QuizResultView(
                    attempt: finished,
                    wpm: wpm,
                    canTryOther: canTryOther,
                    onReadAgain: onReadAgain,
                    onTryOther: { tryOther() },
                    onBackToLibrary: onBackToLibrary
                )
            }
        }
    }

    /// "Try other questions" is only meaningful when the text has more complete sets than the
    /// chosen length uses — otherwise a re-plan would just repeat the same questions.
    private var canTryOther: Bool {
        return QuizPlanner.completeSets(in: quizFile).count > chosenLength.setsNeeded
    }

    private var initialLength: QuizLength {
        let preferred = QuizLength(rawValue: model.preferences.lastQuizLength) ?? .three
        if availableLengths.contains(preferred) { return preferred }
        return availableLengths.first ?? .three
    }

    // MARK: Transitions

    private func begin(_ length: QuizLength) {
        model.preferences.lastQuizLength = length.rawValue
        chosenLength = length
        var rng = SystemRandomNumberGenerator()
        let lastShown = model.library.quizRecord(for: contentKey)?.lastSetsShown ?? []
        let plan = QuizPlanner.plan(file: quizFile, length: length, lastSetsShown: lastShown, using: &rng)
        chosenSets = plan.sets
        attempt = QuizAttempt(questions: plan.questions)
        recordSaved = false
        withAnimation(TideMotion.controls) { phase = .questions }
    }

    private func pick(_ index: Int) {
        guard var current = attempt, !current.isAnswered else { return }
        current.pick(index)
        if current.wasCorrect(current.index) == true {
            TideHaptics.lightImpact()
        }
        attempt = current
    }

    private func next() {
        guard var current = attempt else { return }
        if current.isLast {
            finish(current)
            return
        }
        current.advance()
        attempt = current
    }

    private func finish(_ current: QuizAttempt) {
        if !recordSaved {
            model.library.saveQuizRecord(
                for: contentKey,
                correct: current.correctCount,
                total: current.total,
                length: chosenLength,
                setsShown: chosenSets
            )
            recordSaved = true
            if current.score >= 1 { TideHaptics.success() }
        }
        withAnimation(TideMotion.controls) { phase = .result }
    }

    private func tryOther() {
        // Re-plan the same length, preferring sets not just shown.
        var rng = SystemRandomNumberGenerator()
        let plan = QuizPlanner.plan(file: quizFile, length: chosenLength, lastSetsShown: chosenSets, using: &rng)
        chosenSets = plan.sets
        attempt = QuizAttempt(questions: plan.questions)
        recordSaved = false
        withAnimation(TideMotion.controls) { phase = .questions }
    }
}

// MARK: - Q1 Choose length

private struct QuizChooseLengthView: View {
    let pieceTitle: String
    let lengths: [QuizLength]
    let initialLength: QuizLength
    let onBegin: (QuizLength) -> Void
    let onClose: () -> Void

    @Environment(Localization.self) private var loc
    @Environment(\.tide) private var tide

    @State private var selected: QuizLength = .three

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: TideSpace.l) {
                    VStack(alignment: .leading, spacing: TideSpace.s) {
                        Text(verbatim: pieceTitle)
                            .tideEyebrow()
                            .lineLimit(1)
                        TideHeadline(loc("What was it about?"), size: 44, color: tide.primaryText)
                            .accessibilityIdentifier("quiz.title")
                        Text(verbatim: loc("A few quiet questions about what you just read. No timer. Nothing is shared."))
                            .font(TideFont.body)
                            .foregroundStyle(tide.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: TideSpace.s) {
                        Text(verbatim: loc("How many questions?"))
                            .font(TideFont.label)
                            .foregroundStyle(tide.primaryText)
                        ForEach(lengths, id: \.rawValue) { length in
                            lengthCard(length)
                        }
                    }
                }
                .padding(.horizontal, TideSpace.screenMargin)
                .padding(.top, TideSpace.m)
                .padding(.bottom, TideSpace.xxl)
            }
            footer
        }
        .onAppear { selected = initialLength }
    }

    private var topBar: some View {
        HStack {
            Spacer()
            TideRoundIconButton(systemName: "xmark", label: loc("Close")) { onClose() }
                .accessibilityIdentifier("quiz.close")
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.top, TideSpace.s)
    }

    private func lengthCard(_ length: QuizLength) -> some View {
        let isSelected = selected == length
        return Button {
            selected = length
            TideHaptics.selection()
        } label: {
            HStack(spacing: TideSpace.m) {
                Text(verbatim: "\(length.rawValue)")
                    .font(TideFont.display(60, weight: .regular, italic: true))
                    .foregroundStyle(isSelected ? tide.onAction : tide.primaryText)
                Text(verbatim: lengthName(length))
                    .font(TideFont.button)
                    .foregroundStyle(isSelected ? tide.onAction : tide.primaryText)
                Spacer()
                dropletCluster(count: length.rawValue, on: isSelected)
            }
            .padding(.horizontal, TideSpace.l)
            .frame(height: 92)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous)
                    .fill(isSelected ? tide.actionFill : tide.surface)
            )
            .contentShape(RoundedRectangle(cornerRadius: TideRadius.card, style: .continuous))
        }
        .buttonStyle(TidePressScaleStyle())
        .accessibilityIdentifier("quiz.length.\(length.rawValue)")
        .accessibilityLabel(Text(verbatim: "\(length.rawValue) — \(lengthName(length))"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func dropletCluster(count: Int, on selected: Bool) -> some View {
        let shown = min(count, 3)
        let color = selected ? tide.onAction : tide.water
        return HStack(spacing: 4) {
            ForEach(0..<shown, id: \.self) { _ in
                Image(systemName: "drop.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(color)
            }
            if count > 3 {
                Text(verbatim: "×\(count / 3)")
                    .font(TideFont.meta)
                    .foregroundStyle(color)
            }
        }
        .accessibilityHidden(true)
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Button {
                onBegin(selected)
            } label: {
                Text(verbatim: loc.fmt("Begin · %d questions", selected.rawValue))
            }
            .buttonStyle(TidePrimaryButtonStyle())
            .accessibilityIdentifier("quiz.begin")

            Button { onClose() } label: {
                Text(verbatim: loc("Not now"))
            }
            .buttonStyle(TideTextButtonStyle(underlined: true))
            .accessibilityIdentifier("quiz.notNow")
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.bottom, TideSpace.l)
    }

    private func lengthName(_ length: QuizLength) -> String {
        switch length {
        case .three: return loc("A glance")
        case .six: return loc("A closer look")
        case .nine: return loc("The whole story")
        }
    }
}

// MARK: - Q2/Q3 Question + feedback

private struct QuizQuestionView: View {
    let attempt: QuizAttempt
    let onPick: (Int) -> Void
    let onNext: () -> Void
    let onClose: () -> Void

    @Environment(Localization.self) private var loc
    @Environment(\.tide) private var tide

    private var question: PresentedQuestion { attempt.current }
    private var pick: Int? { attempt.picks[attempt.index] }
    private var answered: Bool { pick != nil }

    var body: some View {
        VStack(spacing: 0) {
            topRow
            ScrollView {
                VStack(alignment: .leading, spacing: TideSpace.l) {
                    VStack(alignment: .leading, spacing: TideSpace.s) {
                        Text(verbatim: loc.fmt("Question %d of %d", attempt.index + 1, attempt.total))
                            .tideEyebrow()
                        Text(verbatim: question.source.question)
                            .font(TideFont.display(28, weight: .regular))
                            .foregroundStyle(tide.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minHeight: 96, alignment: .top)
                    }
                    answers
                    if answered {
                        feedbackCard
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, TideSpace.screenMargin)
                .padding(.top, TideSpace.m)
                .padding(.bottom, TideSpace.xxl)
            }
            if answered {
                footer.transition(.opacity)
            }
        }
        .animation(TideMotion.controls, value: answered)
        .animation(TideMotion.controls, value: attempt.index)
    }

    private var topRow: some View {
        HStack(spacing: TideSpace.m) {
            TideRoundIconButton(systemName: "xmark", label: loc("Close")) { onClose() }
                .accessibilityIdentifier("quiz.close")
            StepDroplets(attempt: attempt)
            Spacer()
            Text(verbatim: "\(attempt.index + 1) / \(attempt.total)")
                .font(TideFont.label)
                .foregroundStyle(tide.primaryText)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.top, TideSpace.s)
    }

    private var answers: some View {
        VStack(spacing: TideSpace.s) {
            ForEach(Array(question.answers.enumerated()), id: \.offset) { pair in
                answerButton(index: pair.offset, text: pair.element)
            }
        }
    }

    private func answerButton(index: Int, text: String) -> some View {
        let isCorrect = index == question.correctIndex
        let isChosen = pick == index
        let state = answerState(isCorrect: isCorrect, isChosen: isChosen)
        return Button {
            onPick(index)
        } label: {
            HStack(alignment: .top, spacing: TideSpace.s) {
                Text(verbatim: letter(index))
                    .font(TideFont.display(18, weight: .regular, italic: true))
                    .foregroundStyle(state.fg)
                Text(verbatim: text)
                    .font(TideFont.body)
                    .foregroundStyle(state.fg)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let icon = state.icon {
                    Image(systemName: icon)
                        .foregroundStyle(state.iconColor)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, TideSpace.l)
            .padding(.vertical, TideSpace.m)
            .frame(minHeight: 62)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(state.fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(state.border, lineWidth: state.border == Color.clear ? 0 : 2)
            )
            .opacity(state.dim ? 0.55 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(TidePressScaleStyle())
        .disabled(answered)
        .accessibilityIdentifier("quiz.answer.\(index)")
        .accessibilityLabel(Text(verbatim: accessibilityLabel(index: index, text: text, isCorrect: isCorrect, isChosen: isChosen)))
    }

    private struct AnswerStyle {
        let fill: Color
        let border: Color
        let fg: Color
        let icon: String?
        let iconColor: Color
        let dim: Bool
    }

    private func answerState(isCorrect: Bool, isChosen: Bool) -> AnswerStyle {
        guard answered else {
            return AnswerStyle(fill: tide.surface, border: .clear, fg: tide.primaryText, icon: nil, iconColor: .clear, dim: false)
        }
        if isCorrect {
            return AnswerStyle(fill: tide.actionFill, border: tide.actionFill, fg: tide.onAction, icon: "checkmark.circle.fill", iconColor: tide.water, dim: false)
        }
        if isChosen {
            return AnswerStyle(fill: tide.missTint, border: tide.danger, fg: tide.primaryText, icon: "xmark.circle.fill", iconColor: tide.danger, dim: false)
        }
        return AnswerStyle(fill: tide.surface, border: .clear, fg: tide.primaryText, icon: nil, iconColor: .clear, dim: true)
    }

    private var feedbackCard: some View {
        let correct = pick == question.correctIndex
        return VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: correct ? loc("That’s it.") : loc.fmt("Not quite. It was “%@”.", question.answers[question.correctIndex]))
                .font(TideFont.label)
                .foregroundStyle(tide.primaryText)
            Text(verbatim: question.source.quote)
                .font(TideFont.display(16, weight: .regular, italic: true))
                .foregroundStyle(tide.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(TideSpace.l)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(tide.surface))
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        Button {
            onNext()
        } label: {
            Text(verbatim: attempt.isLast ? loc("See how it went") : loc("Next question"))
        }
        .buttonStyle(TidePrimaryButtonStyle())
        .accessibilityIdentifier("quiz.next")
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.bottom, TideSpace.l)
    }

    private func letter(_ index: Int) -> String {
        let letters = ["A", "B", "C", "D"]
        return index < letters.count ? letters[index] : "\(index + 1)"
    }

    private func accessibilityLabel(index: Int, text: String, isCorrect: Bool, isChosen: Bool) -> String {
        var label = "\(letter(index)). \(text)"
        if answered {
            if isCorrect { label += ", " + loc("correct answer") }
            else if isChosen { label += ", " + loc("your answer") }
        }
        return label
    }
}

// MARK: Step droplets

private struct StepDroplets: View {
    let attempt: QuizAttempt
    @Environment(\.tide) private var tide

    var body: some View {
        HStack(spacing: attempt.total > 6 ? 6 : 8) {
            ForEach(0..<attempt.total, id: \.self) { i in
                Circle()
                    .fill(fill(for: i))
                    .overlay(Circle().stroke(tide.primaryText, lineWidth: fill(for: i) == Color.clear ? 2 : 0))
                    .frame(width: attempt.total > 6 ? 10 : 14, height: attempt.total > 6 ? 10 : 14)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: spokenLabel))
    }

    private func fill(for i: Int) -> Color {
        if i == attempt.index { return tide.water }
        if i < attempt.index {
            return attempt.wasCorrect(i) == true ? tide.actionFill : tide.background
        }
        return .clear
    }

    private var spokenLabel: String {
        return "\(attempt.index + 1) / \(attempt.total)"
    }
}

// MARK: - Q4 Result

private struct QuizResultView: View {
    let attempt: QuizAttempt
    let wpm: Int
    let canTryOther: Bool
    let onReadAgain: () -> Void
    let onTryOther: () -> Void
    let onBackToLibrary: () -> Void

    @Environment(Localization.self) private var loc
    @Environment(\.tide) private var tide

    @State private var poolFill: Double = 0

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: TideSpace.l) {
                    pool
                        .padding(.top, TideSpace.xxl)
                    VStack(spacing: TideSpace.s) {
                        TideHeadline(loc(QuizCopy.headline(score: attempt.score)), size: 38, color: tide.primaryText)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("quiz.result")
                        Text(verbatim: loc.fmt("Read at %d WPM, one word at a time.", wpm))
                            .font(TideFont.meta)
                            .foregroundStyle(tide.secondaryText)
                    }
                    recap
                }
                .padding(.horizontal, TideSpace.screenMargin)
                .padding(.bottom, TideSpace.xxl)
            }
            actions
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2)) { poolFill = attempt.score }
        }
    }

    private var pool: some View {
        let diameter: CGFloat = 190
        return ZStack {
            Circle().fill(tide.surface)
            GeometryReader { proxy in
                Rectangle()
                    .fill(tide.water)
                    .frame(height: proxy.size.height * poolFill)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .clipShape(Circle())
            Circle().stroke(tide.border, lineWidth: 2)
            VStack(spacing: -4) {
                Text(verbatim: "\(attempt.correctCount)")
                    .font(TideFont.display(84, weight: .regular))
                    .foregroundStyle(tide.primaryText)
                Text(verbatim: loc.fmt("of %d", attempt.total))
                    .font(TideFont.display(20, weight: .regular, italic: true))
                    .foregroundStyle(tide.secondaryText)
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: loc.fmt("%d of %d correct", attempt.correctCount, attempt.total)))
    }

    private var recap: some View {
        VStack(spacing: TideSpace.s) {
            ForEach(Array(attempt.questions.enumerated()), id: \.offset) { pair in
                recapRow(index: pair.offset, question: pair.element)
            }
        }
    }

    private func recapRow(index: Int, question: PresentedQuestion) -> some View {
        let correct = attempt.wasCorrect(index) == true
        return HStack(alignment: .top, spacing: TideSpace.s) {
            Image(systemName: correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(correct ? tide.accentText : tide.danger)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: question.source.recap)
                    .font(TideFont.label)
                    .foregroundStyle(tide.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if !correct {
                    Text(verbatim: loc.fmt("It was “%@”.", question.source.answers[question.source.correctIndex]))
                        .font(TideFont.meta)
                        .foregroundStyle(tide.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(TideSpace.m)
        .background(RoundedRectangle(cornerRadius: TideRadius.control, style: .continuous).fill(tide.surface))
    }

    private var actions: some View {
        VStack(spacing: 6) {
            Button { onReadAgain() } label: {
                Text(verbatim: loc("Read again"))
            }
            .buttonStyle(TidePrimaryButtonStyle())
            .accessibilityIdentifier("quiz.readAgain")

            if canTryOther {
                Button { onTryOther() } label: {
                    Text(verbatim: loc("Try other questions"))
                }
                .buttonStyle(TideSecondaryButtonStyle())
                .accessibilityIdentifier("quiz.tryOther")
            }

            Button { onBackToLibrary() } label: {
                Text(verbatim: loc("Back to library"))
            }
            .buttonStyle(TideTextButtonStyle(underlined: true))
            .accessibilityIdentifier("quiz.backToLibrary")
        }
        .padding(.horizontal, TideSpace.screenMargin)
        .padding(.bottom, TideSpace.l)
    }
}
