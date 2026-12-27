import AufblickCore
import DeviceActivity
import Foundation

/// Screen Time wakes this up when a session is over, even if Aufblick isn't running.
/// A session ends on the warning, and the end of the interval is the safety net (see `MonitorPlan`).
final class MonitorExtension: DeviceActivityMonitor {
    override func intervalWillEndWarning(for activity: DeviceActivityName) {
        super.intervalWillEndWarning(for: activity)
        Gatekeeper.live().closeAfterCallback(at: .now)
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        Gatekeeper.live().closeAfterCallback(at: .now)
    }
}
