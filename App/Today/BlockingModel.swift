import AufblickCore
import Foundation
import Observation

/// Shows the shared state on screen and passes the user's decisions to the gatekeeper.
@Observable
final class BlockingModel {
    private(set) var state: BlockingState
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

    /// Moments at which the screen has to redraw because the status changes by itself.
    func statusChanges(after now: Date) -> [Date] {
        var dates = [now]
        // Session, break and midnight can follow each other without the user doing anything.
        while dates.count < 4, let next = dates.last.flatMap({ status(at: $0).changesAt }) {
            dates.append(next)
        }
        // `TimelineView` skips the last date of an explicit schedule and then keeps the processor busy
        // (developer.apple.com/forums/thread/747598), so the last one has to be out of reach.
        return dates + [.distantFuture]
    }

    func startSession(minutes: Int) throws {
        state = try gatekeeper.startSession(minutes: minutes, at: .now)
    }

    func useEmergencyPass() throws {
        state = try gatekeeper.useEmergencyPass(at: .now)
    }

    /// Picks up what the shield did in the background, and repairs the shield if a callback was lost.
    func refresh() {
        state = gatekeeper.state
        protection.refresh()
        gatekeeper.closeIfDue(at: .now)
    }
}

extension BlockingModel {
    static func live() -> BlockingModel {
        #if DEBUG
        if let scene = DebugScene.fromLaunchArguments { return scene.makeBlocking() }
        #endif
        return BlockingModel(gatekeeper: .live(), protection: .live())
    }
}
