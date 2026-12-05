// Haptics.swift — the three haptics the design uses (spec §7).
// Selection on each speed / word step, light impact on pause, success on completion. None per word.

import UIKit

enum TideHaptics {
    /// One speed or word-count step; tab changes.
    static func selection() {
        let generator: UISelectionFeedbackGenerator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }

    /// Pause.
    static func lightImpact() {
        let generator: UIImpactFeedbackGenerator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
    }

    /// Reading completed.
    static func success() {
        let generator: UINotificationFeedbackGenerator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }
}
