// Localization.swift — in-app language switch (English, Latvian, Russian).
//
// Design: the ENGLISH string is its own key. `loc("Settings")` returns the English text in English
// mode, or the matching entry from the active language's table. A missing entry falls back to the
// English string, so partial coverage degrades to English instead of showing a key or a blank.
//
// Reactivity: `Localization` reads `preferences.appLanguage` on every lookup. Because Preferences is
// @Observable and the lookup happens inside a SwiftUI body, switching language re-renders every view
// that shows a localized string. Content (catalog categories/texts) is language-scoped separately,
// see CatalogRepository.

import Foundation
import Observation

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case en
    case lv
    case ru

    var id: String { rawValue }

    /// The code stored on catalog items/categories (`CatalogItem.language`).
    var catalogCode: String { rawValue }

    /// The language's own name, shown in the picker regardless of the current UI language.
    var endonym: String {
        switch self {
        case .en: return "English"
        case .lv: return "Latviešu"
        case .ru: return "Русский"
        }
    }

    /// Languages offered in the picker right now. Russian is built but hidden until its content
    /// is ready; its tables and catalog entries stay in place for when it is re-enabled.
    static var selectable: [AppLanguage] { [.en, .lv] }

    /// Best supported, currently-offered match for the device's preferred languages; `.en` otherwise.
    static var deviceDefault: AppLanguage {
        for identifier in Locale.preferredLanguages {
            let code: String = String(identifier.prefix(2)).lowercased()
            if let match = AppLanguage(rawValue: code), AppLanguage.selectable.contains(match) {
                return match
            }
        }
        return .en
    }
}

@MainActor
@Observable
final class Localization {
    @ObservationIgnored private let preferences: Preferences

    init(preferences: Preferences) {
        self.preferences = preferences
    }

    /// The active UI language (reactive: reads the observed preference).
    var language: AppLanguage { preferences.appLanguage }

    // MARK: Lookup

    /// Translate an English UI string. Unknown strings fall back to English.
    func callAsFunction(_ english: String) -> String {
        return string(english)
    }

    func string(_ english: String) -> String {
        switch language {
        case .en:
            return english
        case .lv:
            return Localization.lvStrings[english] ?? english
        case .ru:
            return Localization.ruStrings[english] ?? english
        }
    }

    /// Translate an English format template, then substitute. The template's placeholders
    /// (%@, %d, …) must appear in every translation in the same order.
    func fmt(_ englishTemplate: String, _ arguments: CVarArg...) -> String {
        let template: String = string(englishTemplate)
        return String(format: template, arguments: arguments)
    }

    // MARK: Pluralized / composed phrases

    /// Noun for a count of words: EN "word"/"words", LV/RU correct plural forms.
    func wordsUnit(_ n: Int) -> String {
        switch language {
        case .en: return n == 1 ? "word" : "words"
        case .lv: return Localization.lvPlural(n, one: "vārds", other: "vārdi")
        case .ru: return Localization.ruPlural(n, one: "слово", few: "слова", many: "слов")
        }
    }

    /// Noun for a count of reads/pieces in a genre.
    func piecesUnit(_ n: Int) -> String {
        switch language {
        case .en: return n == 1 ? "piece" : "pieces"
        case .lv: return Localization.lvPlural(n, one: "teksts", other: "teksti")
        case .ru: return Localization.ruPlural(n, one: "текст", few: "текста", many: "текстов")
        }
    }

    /// "3 min · 120 words" style metrics line used on list rows.
    func metrics(wordCount: Int, wpm: Int) -> String {
        let time: String = readingTimeLabel(wordCount: wordCount, wpm: wpm)
        return time + " · " + "\(wordCount) " + wordsUnit(wordCount)
    }

    /// Accessibility value for the words-on-screen stepper.
    func wordsOnScreenSpoken(_ n: Int) -> String {
        switch language {
        case .en:
            return n == 1 ? "1 word on screen" : "\(n) words on screen"
        case .lv:
            return "\(n) \(Localization.lvPlural(n, one: "vārds", other: "vārdi")) uz ekrāna"
        case .ru:
            return "\(n) \(Localization.ruPlural(n, one: "слово", few: "слова", many: "слов")) на экране"
        }
    }

    /// Accessibility value for the speed slider / reader.
    func wordsPerMinuteSpoken(_ n: Int) -> String {
        switch language {
        case .en: return "\(n) words per minute"
        case .lv: return "\(n) vārdi minūtē"
        case .ru: return "\(n) слов в минуту"
        }
    }

    /// "at 250 WPM" subtitle under the reading-time stat.
    func atWpm(_ n: Int) -> String {
        switch language {
        case .en: return "at \(n) WPM"
        case .lv: return "ar \(n) WPM"
        case .ru: return "при \(n) сл/мин"
        }
    }

    /// "1,204" in English, "1 204" (with a no-break space) in Latvian and Russian.
    func number(_ n: Int) -> String {
        let formatter: NumberFormatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = language == .en ? "," : "\u{00A0}"
        return formatter.string(from: NSNumber(value: n)) ?? String(n)
    }

    /// "1,204 words"
    func wordsLabel(_ n: Int) -> String {
        return number(n) + " " + wordsUnit(n)
    }

    /// "42 percent read", for VoiceOver.
    func percentRead(_ n: Int) -> String {
        switch language {
        case .en: return "\(n) percent read"
        case .lv: return Localization.lvPlural(n, one: "izlasīts \(n) procents", other: "izlasīti \(n) procenti")
        case .ru: return "прочитано \(n) " + Localization.ruPlural(n, one: "процент", few: "процента", many: "процентов")
        }
    }

    /// "42 of 310 words, 14 percent", for VoiceOver.
    func statusSpoken(completed: Int, total: Int, progress: Double) -> String {
        let percent: Int = ReaderFormat.percent(progress)
        switch language {
        case .en:
            return ReaderFormat.statusSpoken(completed: completed, total: total, progress: progress)
        case .lv:
            return "\(completed) no \(total) " + Localization.lvPlural(total, one: "vārda", other: "vārdiem")
                + ", \(percent) " + Localization.lvPlural(percent, one: "procents", other: "procenti")
        case .ru:
            return "\(completed) из \(total) " + Localization.ruPlural(total, one: "слова", few: "слов", many: "слов")
                + ", \(percent) " + Localization.ruPlural(percent, one: "процент", few: "процента", many: "процентов")
        }
    }

    /// "Read in 3 min 20 s"; nil when too short to be worth showing.
    func readIn(seconds: Double) -> String? {
        guard let english: String = ReaderFormat.elapsedLabel(seconds: seconds) else { return nil }
        let time: String = String(english.dropFirst("Read in ".count))
        switch language {
        case .en: return english
        case .lv: return "Izlasīts \(time) laikā"
        case .ru: return "Прочитано за " + time.replacingOccurrences(of: "min", with: "мин").replacingOccurrences(of: "s", with: "с")
        }
    }

    /// The line under the editor's counter.
    func editorHelper(_ helper: TextEditorModel.Helper) -> String {
        switch (language, helper) {
        case (.en, _), (_, .emptyBody), (_, .nearLimit):
            return string(helper.english)
        case (.lv, .bodyOver(let n)):
            return "Tekstā ir \(number(n)) " + Localization.lvPlural(n, one: "rakstzīme", other: "rakstzīmes") + " par daudz. Saīsini to, lai saglabātu."
        case (.lv, .titleOver(let n)):
            return "Nosaukumā ir \(number(n)) " + Localization.lvPlural(n, one: "rakstzīme", other: "rakstzīmes") + " par daudz. Drīkst būt līdz 100."
        case (.ru, .bodyOver(let n)):
            return "Лишних символов в тексте: \(number(n)). Сократите его, чтобы сохранить."
        case (.ru, .titleOver(let n)):
            return "Лишних символов в названии: \(number(n)). Допустимо до 100."
        }
    }

    /// Reading-time estimate, localized. `short` gives the narrow "< 1 min" tile form.
    func readingTimeLabel(wordCount: Int, wpm: Int, short: Bool = false) -> String {
        let seconds: Double = ReaderTiming.estimatedSeconds(wordCount: wordCount, wpm: wpm)
        if seconds < 60 {
            switch language {
            case .en: return short ? "< 1 min" : "under 1 min"
            case .lv: return short ? "< 1 min" : "mazāk par 1 min"
            case .ru: return short ? "< 1 мин" : "меньше 1 мин"
            }
        }
        let minutes: Int = max(1, Int((seconds / 60.0).rounded()))
        switch language {
        case .en: return "\(minutes) min"
        case .lv: return "\(minutes) min"
        case .ru: return "\(minutes) мин"
        }
    }

    // MARK: Plural rules

    /// Latvian: a count ending in 1 (but not 11) takes the singular; everything else the plural.
    static func lvPlural(_ n: Int, one: String, other: String) -> String {
        let abs: Int = Swift.abs(n)
        if abs % 10 == 1 && abs % 100 != 11 { return one }
        return other
    }

    /// Russian three-form plural.
    static func ruPlural(_ n: Int, one: String, few: String, many: String) -> String {
        let abs: Int = Swift.abs(n)
        let mod10: Int = abs % 10
        let mod100: Int = abs % 100
        if mod10 == 1 && mod100 != 11 { return one }
        if (2...4).contains(mod10) && !(12...14).contains(mod100) { return few }
        return many
    }
}
