import AufblickCore
import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

extension DeviceActivityName {
    /// Runs while the protected apps are open. Only one at a time, so a new one replaces the old one.
    nonisolated static var openApps: Self { Self("openApps") }
}

/// Opens and closes the protected apps through Apple's Screen Time.
nonisolated struct ScreenTimeShield: AppShield {
    private let settings = ManagedSettingsStore(named: .init("protectedApps"))

    /// Schedules the closing first. If that fails, the apps must not open, or they'd stay open.
    func openApps(from start: Date, until end: Date) throws {
        let plan = MonitorPlan(from: start, until: end)
        let schedule = DeviceActivitySchedule(
            intervalStart: components(of: plan.intervalStart),
            intervalEnd: components(of: plan.intervalEnd),
            repeats: false,
            warningTime: DateComponents(minute: Int(plan.warning) / 60, second: Int(plan.warning) % 60))
        let center = DeviceActivityCenter()
        center.stopMonitoring([.openApps])
        try center.startMonitoring(.openApps, during: schedule)
        settings.clearAllSettings()
    }

    func closeApps() {
        // If the choice can't be read, the shield stays as it is. An empty one would open every app.
        guard let selection = ProtectedApps.stored() else { return }
        settings.shield.applications = selection.applicationTokens
        settings.shield.applicationCategories = .specific(selection.categoryTokens)
        settings.shield.webDomains = selection.webDomainTokens
        settings.shield.webDomainCategories = .specific(selection.categoryTokens)
    }

    private func components(of date: Date) -> DateComponents {
        Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
    }
}
