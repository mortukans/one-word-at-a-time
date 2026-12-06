// Preferences.swift — small reader preferences persisted in UserDefaults.
//
// Each public property is a computed wrapper over a private stored property. The stored
// properties are tracked by @Observable, so SwiftUI still observes reads of the public ones;
// persistence and clamping live in the explicit setters (no reliance on didSet, no recursion).

import Foundation
import Observation

@MainActor
@Observable
final class Preferences {
    private enum Keys {
        static let wpm = "pref.wpm"
        static let groupSize = "pref.groupSize"
        static let fontSize = "pref.fontSize"
        static let theme = "pref.theme"
        static let punctuationPauses = "pref.punctuationPauses"
        static let keepScreenAwake = "pref.keepScreenAwake"
        static let onboardingSeen = "pref.onboardingSeen"
        static let swipeLeftIsFaster = "pref.swipeLeftIsFaster"
        static let readerHintSeen = "pref.readerHintSeen"
        static let appLanguage = "pref.appLanguage"
        static let peekEnabled = "pref.peekEnabled"
        static let lastQuizLength = "pref.lastQuizLength"
    }

    private let defaults: UserDefaults

    private var storedWPM: Int = ReaderLimits.wpmDefault
    private var storedGroupSize: Int = ReaderLimits.groupDefault
    private var storedFontSize: ReaderFontSize = ReaderFontSize.medium
    private var storedTheme: ReaderTheme = ReaderTheme.system
    private var storedPunctuationPauses: Bool = true
    private var storedKeepScreenAwake: Bool = true
    private var storedOnboardingSeen: Bool = false
    private var storedSwipeLeftIsFaster: Bool = true
    private var storedReaderHintSeen: Bool = false
    private var storedAppLanguage: AppLanguage = AppLanguage.en
    private var storedPeekEnabled: Bool = true
    private var storedLastQuizLength: Int = 3

    var wpm: Int {
        get { return storedWPM }
        set {
            let clamped: Int = ReaderLimits.clampWPM(newValue)
            if clamped != storedWPM {
                storedWPM = clamped
            }
            defaults.set(clamped, forKey: Keys.wpm)
        }
    }

    var groupSize: Int {
        get { return storedGroupSize }
        set {
            let clamped: Int = ReaderLimits.clampGroup(newValue)
            if clamped != storedGroupSize {
                storedGroupSize = clamped
            }
            defaults.set(clamped, forKey: Keys.groupSize)
        }
    }

    var fontSize: ReaderFontSize {
        get { return storedFontSize }
        set {
            if newValue != storedFontSize {
                storedFontSize = newValue
            }
            defaults.set(newValue.rawValue, forKey: Keys.fontSize)
        }
    }

    var theme: ReaderTheme {
        get { return storedTheme }
        set {
            if newValue != storedTheme {
                storedTheme = newValue
            }
            defaults.set(newValue.rawValue, forKey: Keys.theme)
        }
    }

    var punctuationPauses: Bool {
        get { return storedPunctuationPauses }
        set {
            if newValue != storedPunctuationPauses {
                storedPunctuationPauses = newValue
            }
            defaults.set(newValue, forKey: Keys.punctuationPauses)
        }
    }

    var keepScreenAwake: Bool {
        get { return storedKeepScreenAwake }
        set {
            if newValue != storedKeepScreenAwake {
                storedKeepScreenAwake = newValue
            }
            defaults.set(newValue, forKey: Keys.keepScreenAwake)
        }
    }

    var onboardingSeen: Bool {
        get { return storedOnboardingSeen }
        set {
            if newValue != storedOnboardingSeen {
                storedOnboardingSeen = newValue
            }
            defaults.set(newValue, forKey: Keys.onboardingSeen)
        }
    }

    /// Default true.
    var swipeLeftIsFaster: Bool {
        get { return storedSwipeLeftIsFaster }
        set {
            if newValue != storedSwipeLeftIsFaster {
                storedSwipeLeftIsFaster = newValue
            }
            defaults.set(newValue, forKey: Keys.swipeLeftIsFaster)
        }
    }

    /// Default false.
    var readerHintSeen: Bool {
        get { return storedReaderHintSeen }
        set {
            if newValue != storedReaderHintSeen {
                storedReaderHintSeen = newValue
            }
            defaults.set(newValue, forKey: Keys.readerHintSeen)
        }
    }

    /// UI language and the language of the browsable content. Persisted; not cleared by resets.
    var appLanguage: AppLanguage {
        get { return storedAppLanguage }
        set {
            if newValue != storedAppLanguage {
                storedAppLanguage = newValue
            }
            defaults.set(newValue.rawValue, forKey: Keys.appLanguage)
        }
    }

    /// Hold-to-peek: press and hold the word to reveal the surrounding sentence. Default true.
    var peekEnabled: Bool {
        get { return storedPeekEnabled }
        set {
            if newValue != storedPeekEnabled {
                storedPeekEnabled = newValue
            }
            defaults.set(newValue, forKey: Keys.peekEnabled)
        }
    }

    /// The quiz length (3/6/9) the user last chose; the quiz defaults to it. Clamped to {3,6,9}.
    var lastQuizLength: Int {
        get { return storedLastQuizLength }
        set {
            let clamped: Int = (newValue == 6 || newValue == 9) ? newValue : 3
            if clamped != storedLastQuizLength {
                storedLastQuizLength = clamped
            }
            defaults.set(clamped, forKey: Keys.lastQuizLength)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let value = defaults.object(forKey: Keys.wpm) as? Int {
            storedWPM = ReaderLimits.clampWPM(value)
        }
        if let value = defaults.object(forKey: Keys.groupSize) as? Int {
            storedGroupSize = ReaderLimits.clampGroup(value)
        }
        if let raw = defaults.string(forKey: Keys.fontSize), let value = ReaderFontSize(rawValue: raw) {
            storedFontSize = value
        }
        if let raw = defaults.string(forKey: Keys.theme), let value = ReaderTheme(rawValue: raw) {
            storedTheme = value
        }
        if let value = defaults.object(forKey: Keys.punctuationPauses) as? Bool {
            storedPunctuationPauses = value
        }
        if let value = defaults.object(forKey: Keys.keepScreenAwake) as? Bool {
            storedKeepScreenAwake = value
        }
        if let value = defaults.object(forKey: Keys.onboardingSeen) as? Bool {
            storedOnboardingSeen = value
        }
        if let value = defaults.object(forKey: Keys.swipeLeftIsFaster) as? Bool {
            storedSwipeLeftIsFaster = value
        }
        if let value = defaults.object(forKey: Keys.readerHintSeen) as? Bool {
            storedReaderHintSeen = value
        }
        if let raw = defaults.string(forKey: Keys.appLanguage), let value = AppLanguage(rawValue: raw) {
            storedAppLanguage = value
        } else {
            // First launch: start in the device's language when it is one we support.
            storedAppLanguage = AppLanguage.deviceDefault
        }
        // Never sit in a language that is not currently offered (e.g. Russian while hidden).
        if !AppLanguage.selectable.contains(storedAppLanguage) {
            storedAppLanguage = AppLanguage.en
        }
        if let value = defaults.object(forKey: Keys.peekEnabled) as? Bool {
            storedPeekEnabled = value
        }
        if let value = defaults.object(forKey: Keys.lastQuizLength) as? Int {
            storedLastQuizLength = (value == 6 || value == 9) ? value : 3
        }
    }

    /// wpm 250, group 1, font medium, theme system, pauses on, awake on, swipeLeftIsFaster true.
    /// Keeps `onboardingSeen` and `readerHintSeen`.
    func resetReadingDefaults() {
        wpm = ReaderLimits.wpmDefault
        groupSize = ReaderLimits.groupDefault
        fontSize = ReaderFontSize.medium
        theme = ReaderTheme.system
        punctuationPauses = true
        keepScreenAwake = true
        swipeLeftIsFaster = true
        peekEnabled = true
    }

    /// Everything, including `onboardingSeen = false` and `readerHintSeen = false`.
    func resetAll() {
        resetReadingDefaults()
        onboardingSeen = false
        readerHintSeen = false
    }
}
