import AufblickCore
import SwiftUI

/// The two tabs. A third one only comes when there is something to put into it.
struct RootView: View {
    private enum Screen { case today, toDos }

    let blocking: BlockingModel
    let today: TodayModel

    @Environment(\.scenePhase) private var scenePhase
    @State private var screen = Screen.today
    @State private var isWritingToDo = false

    /// Only makes the screen draw again. What it shows always comes from the current time.
    @State private var redraws = 0

    var body: some View {
        let _ = redraws
        let now = Date.now
        let moment = blocking.moment(at: now)
        TabView(selection: $screen) {
            Tab(value: Screen.today) {
                TodayView(blocking: blocking, today: today, status: moment.status, now: now, onOpenToDos: openToDos)
            } label: {
                Label { Text(.tabToday) } icon: { Image(systemName: "sun.max") }
            }
            Tab(value: Screen.toDos) {
                ToDosView(model: today, isWriting: $isWritingToDo)
            } label: {
                Label { Text(.todosTitle) } icon: { Image(systemName: "checklist") }
            }
        }
        // The break is night: both tabs go dark with the sky, and the clock stays readable.
        .preferredColorScheme(blocking.isProtecting && moment.status.isNight ? .dark : DebugAppearance.colorScheme)
        .sensoryFeedback(.success, trigger: today.doneCount(at: now)) { $1 > $0 }
        .onChange(of: moment.reach == nil) { _, isOver in
            if isOver { blocking.forgetEndedReach(at: now) }
        }
        // Here and not in a tab, because a hidden tab might miss it.
        .onChange(of: scenePhase, initial: true, scenePhaseChanged)
        .task(id: scenePhase == .background ? nil : moment) { await redraw(after: moment) }
    }

    /// Not with a `TimelineView`: every clock from the system inside it would draw both tabs again for every frame.
    private func redraw(after shown: Moment) async {
        guard scenePhase != .background else { return }
        while !Task.isCancelled {
            do { try await Task.sleep(towards: blocking.moment(at: .now).changesAt) } catch { return }
            if blocking.moment(at: .now) != shown { redraws += 1 }
        }
    }

    private func scenePhaseChanged(from _: ScenePhase, to phase: ScenePhase) {
        switch phase {
        case .active:
            blocking.refresh()
            today.refresh()
        case .background:
            today.leave()
            // In case a callback was lost, the apps close now at the latest.
            blocking.refresh()
            // Whoever comes back from the shield should land on Today, not in the list.
            if blocking.isProtecting { screen = .today }
        default:
            break
        }
    }

    private func openToDos(writing: Bool) {
        isWritingToDo = writing
        screen = .toDos
    }
}

#if DEBUG
#Preview("Setup") { RootView(blocking: DebugScene.setup.makeBlocking(), today: DebugScene.makeToday()) }
#Preview("Ready") { RootView(blocking: DebugScene.ready.makeBlocking(), today: DebugScene.makeToday()) }
#Preview("Reached") {
    RootView(blocking: DebugScene.ready.makeBlocking(reached: .example), today: DebugScene.makeToday())
}
#Preview("To-dos") { RootView(blocking: DebugScene.ready.makeBlocking(), today: DebugScene.makeToday(.many)) }
#Preview("Session") { RootView(blocking: DebugScene.session.makeBlocking(), today: DebugScene.makeToday(.few)) }
#Preview("Pause") { RootView(blocking: DebugScene.pause.makeBlocking(), today: DebugScene.makeToday(.few)) }
#Preview("Limit") { RootView(blocking: DebugScene.limit.makeBlocking(), today: DebugScene.makeToday()) }
#endif
