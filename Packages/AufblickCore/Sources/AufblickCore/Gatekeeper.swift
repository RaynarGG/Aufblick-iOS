import Foundation

/// Opens and closes the protected apps. `Gatekeeper` decides when; this only carries it out.
public protocol AppShield {
    func openApps(from start: Date, until end: Date) throws
    func closeApps()
}

/// The one place that changes the shared state. The app and the extensions run in separate
/// processes, so every call reads the stored state again instead of trusting an old copy.
public struct Gatekeeper {
    /// Screen Time may call back a few seconds before the exact end.
    static let callbackTolerance: TimeInterval = 30

    private let store: BlockingStateStore
    private let shield: any AppShield
    private let calendar: Calendar

    public init(store: BlockingStateStore, shield: any AppShield, calendar: Calendar) {
        self.store = store
        self.shield = shield
        self.calendar = calendar
    }

    public var state: BlockingState { store.load() }

    public func status(at now: Date) -> BlockingStatus {
        BlockingPolicy.status(of: state, at: now, calendar: calendar)
    }

    /// The session length to offer first: the last one, or the next shorter one that still fits.
    public func suggestedMinutes(at now: Date) -> Int {
        let state = state
        let choices = SessionRules.availableChoices(remainingMinutes: state.remainingMinutes(at: now, calendar: calendar))
        return choices.last { $0 <= state.lastChosenMinutes } ?? choices.first ?? 0
    }

    @discardableResult
    public func startSession(minutes: Int, at now: Date) throws -> BlockingState {
        let previous = state
        let next = try SessionRules.start(minutes: minutes, in: previous, at: now, calendar: calendar)
        return try open(with: next, insteadOf: previous, from: now, until: next.sessionEnd)
    }

    @discardableResult
    public func useEmergencyPass(at now: Date) throws -> BlockingState {
        let previous = state
        let next = try SessionRules.useEmergencyPass(in: previous, at: now, calendar: calendar)
        return try open(with: next, insteadOf: previous, from: now, until: next.emergencyEnd)
    }

    /// Closes the apps unless a session or pass is still running. Safe to call at any time.
    public func closeIfDue(at now: Date) {
        if !status(at: now.addingTimeInterval(Self.callbackTolerance)).appsAreOpen { shield.closeApps() }
    }

    /// Saves first, because replacing the schedule can wake the monitor, which would read the old state
    /// and close the apps again. If Screen Time refuses, nothing is charged and the apps are closed.
    private func open(
        with next: BlockingState, insteadOf previous: BlockingState, from now: Date, until end: Date?
    ) throws -> BlockingState {
        guard let end else { return previous }
        store.save(next)
        do {
            try shield.openApps(from: now, until: end)
        } catch {
            store.save(previous)
            shield.closeApps()
            throw error
        }
        return next
    }
}
