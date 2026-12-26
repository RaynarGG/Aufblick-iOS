import AufblickCore
import Foundation
import Observation

/// The ideas on the Today screen, and what the user makes of them.
@Observable
final class TodayModel {
    private(set) var state: TodayState
    /// Celebrated until the user picks the next idea or leaves.
    private(set) var justFinished: IdeaID?
    private let store: TodayStore
    private let calendar: Calendar

    init(store: TodayStore, calendar: Calendar = .autoupdatingCurrent) {
        self.store = store
        self.calendar = calendar
        state = store.load()
    }

    func ideas(at now: Date) -> [Idea] { state.ideas(at: now, calendar: calendar) }
    func hasOtherIdeas(at now: Date) -> Bool { state.hasOtherIdeas(at: now, calendar: calendar) }
    func energy(at now: Date) -> Energy? { state.energy(at: now, calendar: calendar) }
    func doneCount(at now: Date) -> Int { state.done(at: now, calendar: calendar).count }
    func plan(at now: Date) -> TodayState.Plan? { state.plan(at: now) }

    func setEnergy(_ energy: Energy) { change { $0.setEnergy(energy, at: .now, calendar: calendar) } }
    func showOtherIdeas() { change { $0.showOtherIdeas(at: .now, calendar: calendar) } }
    func start(_ idea: IdeaID) { change { $0.start(idea, at: .now) } }
    func cancel() { change { $0.cancel() } }

    func finish() {
        let finished = plan(at: .now)?.idea
        change { $0.finish(at: .now, calendar: calendar) }
        justFinished = finished
    }

    func refresh() { state = store.load() }

    /// The next visit starts with fresh ideas, on the shield and in the app.
    func leave() { showOtherIdeas() }

    private func change(_ update: (inout TodayState) -> Void) {
        update(&state)
        store.save(state)
        justFinished = nil
    }
}

extension TodayModel {
    static func live() -> TodayModel {
        #if DEBUG
        if DebugScene.fromLaunchArguments != nil { return DebugScene.makeToday() }
        #endif
        return TodayModel(store: .live())
    }
}
