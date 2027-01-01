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
    private let reaches: ReachStore
    private let shield: any AppShield
    private let calendar: Calendar

    public init(store: BlockingStateStore, reaches: ReachStore, shield: any AppShield, calendar: Calendar) {
        self.store = store
        self.reaches = reaches
        self.shield = shield
        self.calendar = calendar
    }

    public var state: BlockingState { store.load() }

    public func status(at now: Date) -> BlockingStatus {
        BlockingPolicy.status(of: state, at: now, calendar: calendar)
    }

    /// What counts for Screen Time and the shield. In the last seconds of a session or pass, a callback may have closed the
    /// apps already, so what follows counts from then on. Nobody else may be that generous: whoever looks at Aufblick
    /// would lose the apps while the countdown still runs.
    public func statusForShield(at now: Date) -> BlockingStatus {
        let status = status(at: now)
        return status.appsAreOpen ? self.status(at: now.addingTimeInterval(Self.callbackTolerance)) : status
    }

    /// The session length to offer first: the last one, or the next shorter one that still fits.
    public func suggestedMinutes(at now: Date) -> Int {
        let state = state
        let choices = SessionRules.availableChoices(remainingMinutes: state.remainingMinutes(at: now, calendar: calendar))
        return choices.last { $0 <= state.lastChosenMinutes } ?? choices.first ?? 0
    }

    /// From Aufblick, where a moment to think comes first.
    @discardableResult
    public func startSession(
        minutes: Int, after wait: Wait, at now: Date, clock: Wait.Instant = .now
    ) throws -> BlockingState {
        guard wait.way == .session, wait.isOver(at: clock) else { throw SessionError.tooEarly }
        return try startSession(minutes: minutes, at: now)
    }

    /// From the shield, which can't show a wait.
    @discardableResult
    public func startSession(minutes: Int, at now: Date) throws -> BlockingState {
        let previous = state
        let next = try SessionRules.start(minutes: minutes, in: previous, at: now, calendar: calendar)
        return try open(with: next, insteadOf: previous, from: now, until: next.sessionEnd)
    }

    /// With Reminders: from Aufblick, where a moment to think comes first.
    @discardableResult
    public func goOn(after wait: Wait, at now: Date, clock: Wait.Instant = .now) throws -> BlockingState {
        guard wait.way == .reminder, wait.isOver(at: clock) else { throw SessionError.tooEarly }
        return try goOn(at: now)
    }

    /// From the shield, which can't show a wait.
    @discardableResult
    public func goOn(at now: Date) throws -> BlockingState {
        let previous = state
        let next = try SessionRules.goOn(in: previous, at: now, calendar: calendar)
        return try open(with: next, insteadOf: previous, from: now, until: next.sessionEnd)
    }

    @discardableResult
    public func useEmergencyPass(
        after wait: Wait, at now: Date, clock: Wait.Instant = .now
    ) throws -> BlockingState {
        guard wait.way == .emergencyPass, wait.isOver(at: clock) else { throw SessionError.tooEarly }
        return try useEmergencyPass(at: now)
    }

    @discardableResult
    func useEmergencyPass(at now: Date) throws -> BlockingState {
        let previous = state
        let next = try SessionRules.useEmergencyPass(in: previous, at: now, calendar: calendar)
        return try open(with: next, insteadOf: previous, from: now, until: next.emergencyEnd)
    }

    /// With another method, apps that were open until the next reminder close.
    public func change(to settings: BlockingSettings, confirmed: Bool = false, at now: Date) throws {
        store.save(try SessionRules.change(to: settings, confirmed: confirmed, in: state, at: now, calendar: calendar))
        closeIfDue(at: now)
    }

    /// Saves which apps are protected, and returns what counts from now on.
    ///
    /// Taking one off the list opens it right away. So whenever the budget can't change, apps are only added. That's
    /// decided at the moment of saving, because a session may have started since Apple's picker opened.
    ///
    /// What iOS can't close isn't saved. The earlier choice stays in force then, and nothing opens.
    public func changeProtectedApps<Choice: ProtectedChoice>(
        from saved: Choice, to chosen: Choice, at now: Date, save: (Choice) -> Void
    ) throws(TooManyApps) -> Choice {
        let isLocked = BlockingPolicy.settingsLock(of: state, at: now, calendar: calendar) != nil
        let next = isLocked ? saved.adding(chosen) : chosen
        guard next.fits else {
            closeIfDue(at: now)
            throw chosen.fits ? .withEarlierOnes : .chosen
        }
        save(next)
        // Whatever changed. Tokens can't be compared: the shield doesn't always get the one from the picker, and a
        // category doesn't tell which app it was.
        reaches.clear()
        closeIfDue(at: now)
        return next
    }

    /// Closes the apps unless a session or pass is still running. Safe to call at any time.
    public func closeIfDue(at now: Date) {
        if !status(at: now).appsAreOpen { shield.closeApps() }
    }

    /// The same for a callback from Screen Time, which can come a little early.
    public func closeAfterCallback(at now: Date) {
        guard !statusForShield(at: now).appsAreOpen else { return }
        if case .untilReminder = status(at: now) {
            // Whoever sees the reminder can go on right away. For that, the time has to be over for Aufblick as well.
            var early = state
            early.sessionEnd = now
            store.save(early)
        }
        shield.closeApps()
    }

    // MARK: What someone reached for

    /// Remembers it for Today. `nil` forgets the one before, because someone decided against it or its token
    /// can't be read.
    public func remember(_ reach: Reach?) {
        // Whoever still sees the shield while iOS lifts it already has what they reached for.
        guard let reach, !status(at: reach.at).appsAreOpen else { return reaches.clear() }
        reaches.save(reach)
    }

    /// What someone reached for a moment ago. If it no longer counts, this deletes it, or a clock that is set back
    /// later would bring it up again.
    public func reach(at now: Date) -> Reach? {
        guard let reach = reaches.load() else { return nil }
        guard reach.counts(at: now) else {
            reaches.clear()
            return nil
        }
        return reach
    }

    /// Someone chose something else in Aufblick. Only ends what the screen showed them: the shield may have sent
    /// them here again since then.
    public func decideAgainst(_ reach: Reach) {
        if reaches.load() == reach { reaches.clear() }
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
        reaches.clear()
        return next
    }
}
