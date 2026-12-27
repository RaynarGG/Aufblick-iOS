import AufblickCore
import Foundation

/// Storage that the app shares with its Screen Time extensions.
nonisolated enum AppGroup {
    static let identifier = "group.com.raynar.aufblick"

    static var defaults: UserDefaults { UserDefaults(suiteName: identifier) ?? .standard }
}

extension Gatekeeper {
    /// The gatekeeper for the real shield. Every process creates its own.
    nonisolated static func live() -> Gatekeeper {
        Gatekeeper(
            store: BlockingStateStore(defaults: AppGroup.defaults),
            reaches: ReachStore(defaults: AppGroup.defaults),
            shield: ScreenTimeShield(),
            calendar: .autoupdatingCurrent)
    }
}

extension TodayStore {
    nonisolated static func live() -> TodayStore { TodayStore(defaults: AppGroup.defaults) }
}

/// "10 min" in the user's language.
nonisolated func minutesText(_ minutes: Int) -> String {
    Duration.seconds(minutes * 60).formatted(.units(allowed: [.minutes], width: .abbreviated))
        // Keeps number and unit on one line.
        .replacing(" ", with: "\u{00A0}")
}
