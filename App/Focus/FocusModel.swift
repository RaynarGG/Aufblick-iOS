import AufblickCore
import Foundation
import Observation

/// Owns the session state on the app's side and passes every change to the shield.
@Observable
final class FocusModel {
    private(set) var state: BlockingState
    private let store: BlockingStateStore
    private let shield: any AppShield
    private let calendar: Calendar

    init(store: BlockingStateStore, shield: any AppShield, calendar: Calendar = .autoupdatingCurrent) {
        self.store = store
        self.shield = shield
        self.calendar = calendar
        state = store.load()
    }

    func status(at now: Date) -> BlockingStatus {
        BlockingPolicy.status(of: state, at: now, calendar: calendar)
    }

    func usedMinutes(at now: Date) -> Int {
        state.usedMinutes(at: now, calendar: calendar)
    }

    func choices(at now: Date) -> [Int] {
        SessionRules.availableChoices(remainingMinutes: state.remainingMinutes(at: now, calendar: calendar))
    }

    func canUseEmergencyPass(at now: Date) -> Bool {
        SessionRules.canUseEmergencyPass(in: state, at: now, calendar: calendar)
    }

    /// Moments at which the screen has to redraw because the status changes by itself.
    func statusChanges(after now: Date) -> [Date] {
        var dates = [now]
        // Session, break and midnight can follow each other without the user doing anything.
        while dates.count < 4, let next = dates.last.flatMap({ status(at: $0).changesAt }) {
            dates.append(next)
        }
        return dates
    }

    func startSession(minutes: Int, at now: Date = .now) throws {
        let next = try SessionRules.start(minutes: minutes, in: state, at: now, calendar: calendar)
        try open(with: next, from: now, until: next.sessionEnd)
    }

    func useEmergencyPass(at now: Date = .now) throws {
        let next = try SessionRules.useEmergencyPass(in: state, at: now, calendar: calendar)
        try open(with: next, from: now, until: next.emergencyEnd)
    }

    /// The shield extensions may have changed the state while the app was in the background.
    func reload() {
        state = store.load()
        if !status(at: .now).appsAreOpen { shield.closeApps() }
    }

    /// Opens first and saves second: if Screen Time refuses, no budget is lost.
    private func open(with next: BlockingState, from now: Date, until end: Date?) throws {
        if let end { try shield.openApps(from: now, until: end) }
        state = next
        store.save(next)
    }
}

extension FocusModel {
    static func live() -> FocusModel {
        #if DEBUG
        if let scene = DebugScene.fromLaunchArguments { return scene.makeModel() }
        #endif
        return FocusModel(store: BlockingStateStore(defaults: .standard), shield: InactiveShield())
    }
}
