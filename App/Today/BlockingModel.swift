import AufblickCore
import FamilyControls
import Foundation
import Observation

/// Shows the shared state on screen and passes the user's decisions to the gatekeeper.
@Observable
final class BlockingModel {
    private(set) var state: BlockingState
    private var lastReach: Reach?
    let protection: Protection
    private let gatekeeper: Gatekeeper
    private let calendar: Calendar
    /// Only UI tests change how long a wait takes.
    private let waitLength: Duration?

    init(
        gatekeeper: Gatekeeper, protection: Protection, calendar: Calendar = .autoupdatingCurrent,
        waitLength: Duration? = nil
    ) {
        self.gatekeeper = gatekeeper
        self.protection = protection
        self.calendar = calendar
        self.waitLength = waitLength
        state = gatekeeper.state
        lastReach = gatekeeper.reach(at: .now)
    }

    var isProtecting: Bool {
        protection.isAuthorized && protection.selection.count > 0
    }

    /// What an open screen shows. The next one needs another drawing.
    func moment(at now: Date) -> Moment {
        Moment(of: state, reach: lastReach, at: now, calendar: calendar)
    }

    func usedMinutes(at now: Date) -> Int {
        state.usedMinutes(at: now, calendar: calendar)
    }

    func choices(at now: Date) -> [Int] {
        SessionRules.availableChoices(remainingMinutes: state.remainingMinutes(at: now, calendar: calendar))
    }

    /// What it will be, if nobody does anything until then.
    func status(at date: Date) -> BlockingStatus {
        BlockingPolicy.status(of: state, at: date, calendar: calendar)
    }

    /// What comes after a session that starts now, or `nil` if it can't start.
    func statusAfterSession(minutes: Int) -> BlockingStatus? {
        SessionRules.statusAfterSession(minutes: minutes, in: state, at: .now, calendar: calendar)
    }

    /// What someone reached for on the shield a moment ago.
    func reach(at now: Date) -> Reach? { moment(at: now).reach }

    // MARK: The way into the apps

    func isOpen(_ way: Wait.Way, at now: Date) -> Bool {
        SessionRules.isOpen(way, in: state, at: now, calendar: calendar)
    }

    /// Someone sets out for the apps, so the moment to think begins.
    func setOut(for way: Wait.Way) -> Wait { Wait(for: way, length: waitLength) }

    func startSession(minutes: Int, after wait: Wait) throws {
        try gatekeeper.startSession(minutes: minutes, after: wait, at: .now)
        load()
    }

    /// With Reminders, until the next one.
    func goOn(after wait: Wait) throws {
        try gatekeeper.goOn(after: wait, at: .now)
        load()
    }

    func useEmergencyPass(after wait: Wait) throws {
        try gatekeeper.useEmergencyPass(after: wait, at: .now)
        load()
    }

    // MARK: Settings

    func settingsLock(at now: Date) -> SettingsLock? {
        BlockingPolicy.settingsLock(of: state, at: now, calendar: calendar)
    }

    /// Whether to show Apple's picker. While the settings are locked, the gatekeeper lets no app off the list, so the
    /// picker would only disappoint. Someone who hasn't chosen any can always start, and so can someone whose choice may be
    /// void or too long: whatever they choose is added.
    func canChooseApps(at now: Date) -> Bool {
        protection.selection.count == 0 || protection.shouldChooseAgain || settingsLock(at: now) == nil
    }

    /// Applies the choice as far as it's possible right now, and closes the apps even if it's the same as before: the
    /// permission may have been missing until a moment ago. If iOS can't close that many, nothing changes.
    func chooseApps(_ chosen: FamilyActivitySelection) throws(TooManyApps) {
        defer { closeIfDue() }
        if chosen != protection.selection { try protection.choose(chosen, through: gatekeeper) }
    }

    /// How the apps are once the settings close, which also happens when someone leaves Aufblick.
    func status(with settings: BlockingSettings, at now: Date) -> BlockingStatus {
        SessionRules.status(with: settings, in: state, at: now, calendar: calendar)
    }

    func wouldBeSpent(with settings: BlockingSettings, at now: Date) -> Bool {
        state.wouldBeSpent(with: settings, at: now, calendar: calendar)
    }

    /// Method and budget stay if a session has started somewhere else meanwhile, or if the new ones would end the day and nobody
    /// confirmed that. Today shows which ones count.
    func change(to settings: BlockingSettings, confirmed: Bool = false) {
        guard settings != state.settings else { return }
        try? gatekeeper.change(to: settings, confirmed: confirmed, at: .now)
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
        protection.refresh()
        closeIfDue()
    }

    /// Aufblick goes to the background. In case a callback was lost, the apps close now at the latest.
    /// The permission is only read when someone comes back: here, one that is back would look as if iOS had been late to say so.
    func leave() {
        closeIfDue()
        protection.leave()
    }

    func closeIfDue() {
        gatekeeper.closeIfDue(at: .now)
        load()
    }

    private func load() {
        state = gatekeeper.state
        lastReach = gatekeeper.reach(at: .now)
    }
}

extension BlockingModel {
    static func live() -> BlockingModel {
        #if DEBUG
        if let scene = DebugScene.fromLaunchArguments {
            return scene.makeBlocking(reached: .fromLaunchArguments, now: DebugScene.launch)
        }
        #endif
        return BlockingModel(gatekeeper: .live(), protection: .live())
    }
}
