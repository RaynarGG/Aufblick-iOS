import AufblickCore
import DeviceActivity
import Foundation

/// Screen Time wakes this up when a session is over, even if Aufblick isn't running.
/// Short sessions end on the warning, longer ones with the interval (see `MonitorPlan`).
final class MonitorExtension: DeviceActivityMonitor {
    override func intervalWillEndWarning(for activity: DeviceActivityName) {
        super.intervalWillEndWarning(for: activity)
        Gatekeeper.live().closeIfDue(at: .now)
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        Gatekeeper.live().closeIfDue(at: .now)
    }
}
