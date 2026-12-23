import SwiftUI

/// How the saves of a screen went, for their haptics.
struct SaveOutcomes {
    private(set) var saved = 0
    private(set) var failed = 0

    mutating func add(_ isSaved: Bool) {
        if isSaved { saved += 1 } else { failed += 1 }
    }
}

extension View {
    func feedback(for outcomes: SaveOutcomes) -> some View {
        sensoryFeedback(.success, trigger: outcomes.saved).sensoryFeedback(.error, trigger: outcomes.failed)
    }
}

/// Has VoiceOver say something that only appears on screen. High, because the focus often moves right after, which would cut it short.
func announce(_ message: String) {
    var announcement = AttributedString(message)
    announcement.accessibilitySpeechAnnouncementPriority = .high
    AccessibilityNotification.Announcement(announcement).post()
}
