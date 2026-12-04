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
    }

    /// Everything, including `onboardingSeen = false` and `readerHintSeen = false`.
    func resetAll() {
        resetReadingDefaults()
        onboardingSeen = false
        readerHintSeen = false
    }
}
