import AufblickCore
import Foundation
import Observation

/// Shows the shared state on screen and passes the user's decisions to the gatekeeper.
@Observable
final class BlockingModel {
    private(set) var state: BlockingState
    private var lastReach: Reach?
    let protection: Protection
    /// Every scene but `-scene setup` skips the setup, because the simulator can't select apps.
    let needsNoSetup: Bool
    private let gatekeeper: Gatekeeper
    private let calendar: Calendar

    init(
        gatekeeper: Gatekeeper, protection: Protection, needsNoSetup: Bool = false,
        calendar: Calendar = .autoupdatingCurrent
    ) {
        self.gatekeeper = gatekeeper
        self.protection = protection
        self.needsNoSetup = needsNoSetup
        self.calendar = calendar
        state = gatekeeper.state
        lastReach = gatekeeper.reach(at: .now)
    }

    var isProtecting: Bool {
        needsNoSetup || (protection.isAuthorized && protection.selection.count > 0)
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

    /// What someone reached for on the shield a moment ago.
    func reach(at now: Date) -> Reach? {
        lastReach.flatMap { $0.counts(at: now) ? $0 : nil }
    }

    /// Moments at which the screen has to redraw because something changes by itself.
    func statusChanges(after now: Date) -> [Date] {
        var dates = BlockingPolicy.statusChanges(of: state, after: now, calendar: calendar)
        if let end = reach(at: now)?.endsAt { dates.append(end) }
        // `TimelineView` skips the last date of an explicit schedule and then keeps the processor busy
        // (developer.apple.com/forums/thread/747598), so the last one has to be out of reach.
        return [now] + dates.sorted() + [.distantFuture]
    }

    func startSession(minutes: Int) throws {
        try gatekeeper.startSession(minutes: minutes, at: .now)
        load()
    }

    func useEmergencyPass() throws {
        try gatekeeper.useEmergencyPass(at: .now)
        load()
    }

    // MARK: Settings

    func settingsLock(at now: Date) -> SettingsLock? {
        BlockingPolicy.settingsLock(of: state, at: now, calendar: calendar)
    }

    /// Taking an app off the list would open it right away, so that has to wait like the budget. Someone who hasn't
    /// chosen any or took back the permission has nothing to open, and always finds the way back.
    func canChooseApps(at now: Date) -> Bool {
        !isProtecting || settingsLock(at: now) == nil
    }

    func wouldBeSpent(withBudget minutes: Int, at now: Date) -> Bool {
        state.wouldBeSpent(withBudget: minutes, at: now, calendar: calendar)
    }

    /// If a session has started somewhere else meanwhile, the budget stays, and Today shows it.
    func changeBudget(to minutes: Int) {
        guard minutes != state.dailyBudgetMinutes else { return }
        try? gatekeeper.changeBudget(to: minutes, at: .now)
        load()
    }

    // MARK: What someone reached for

    /// The user chose something else, so nothing has to remind them of the app any more.
    func decideAgainstApps() {
        if let lastReach { gatekeeper.decideAgainst(lastReach) }
        load()
    }

    /// Deletes a reach that ended while the screen was open. Until then it's only hidden.
    func forgetEndedReach(at now: Date) {
        lastReach = gatekeeper.reach(at: now)
    }

    /// Picks up what the shield did in the background, and repairs the shield if a callback was lost.
    func refresh() {
        load()
        protection.refresh()
        gatekeeper.closeIfDue(at: .now)
    }

    private func load() {
        state = gatekeeper.state
        lastReach = gatekeeper.reach(at: .now)
    }
}

extension BlockingModel {
    static func live() -> BlockingModel {
        #if DEBUG
        if let scene = DebugScene.fromLaunchArguments { return scene.makeBlocking(reached: .fromLaunchArguments) }
        #endif
        return BlockingModel(gatekeeper: .live(), protection: .live())
    }
}
