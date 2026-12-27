import SwiftUI

/// Has VoiceOver say something that changed where it isn't looking. With priority, because it's often in the middle of
/// saying something else.
func announce(_ text: LocalizedStringResource) {
    var announcement = AttributedString(localized: text)
    announcement.accessibilitySpeechAnnouncementPriority = .high
    AccessibilityNotification.Announcement(announcement).post()
}
