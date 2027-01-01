import AufblickCore
import Combine
import SwiftUI

/// The introduction on the first start, and then the three tabs.
struct RootView: View {
    private enum Screen { case today, toDos, habits }

    let onboarding: OnboardingModel
    let blocking: BlockingModel
    let today: TodayModel

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var screen = Screen.today
    @State private var isWritingToDo = false
    /// In the introduction. Lives here, because that one is gone as soon as apps are chosen, while Apple's picker may still
    /// be closing.
    @State private var wantsToChooseApps = false

    /// Only makes the screen draw again. What it shows always comes from the current time.
    @State private var redraws = 0

    var body: some View {
        let _ = redraws
        let now = Date.now
        let moment = blocking.moment(at: now)
        ZStack {
            if onboarding.isDone {
                tabs(moment.status, now)
            } else {
                OnboardingView(onboarding: onboarding, blocking: blocking, today: today) { wantsToChooseApps = true }
            }
        }
        .appChooser(isRequested: $wantsToChooseApps, blocking: blocking)
        .onChange(of: blocking.protection.selection.count, initial: true) { _, count in
            withAnimation(reduceMotion ? nil : .default) { onboarding.protectedAppsChanged(count: count) }
        }
        // The break is night: all tabs go dark with the sky, and the clock stays readable.
        .preferredColorScheme(blocking.isProtecting && moment.status.isNight ? .dark : DebugAppearance.colorScheme)
        .sensoryFeedback(.success, trigger: today.doneCount(at: now)) { $1 > $0 }
        .onChange(of: moment.reach == nil) { _, isOver in
            if isOver { blocking.forgetEndedReach(at: now) }
        }
        // Also when they closed before the time that the plan waits for.
        .onChange(of: moment.status.appsAreOpen, initial: true) { _, areOpen in
            if !areOpen { today.bringPlanForward() }
        }
        // Here and not in a tab, because a hidden tab might miss it.
        .onChange(of: scenePhase, initial: true, scenePhaseChanged)
        // Not in the background, where a change means that someone is in the iOS Settings. Coming back reads it anyway.
        .task(id: scenePhase == .active) {
            guard scenePhase == .active else { return }
            for await _ in blocking.protection.permissionChanges.values { blocking.refresh() }
        }
        .task(id: scenePhase == .background ? nil : moment) { await redraw(after: moment) }
    }

    private func tabs(_ status: BlockingStatus, _ now: Date) -> some View {
        TabView(selection: $screen) {
            Tab(value: Screen.today) {
                TodayView(blocking: blocking, today: today, status: status, now: now, onWriteToDo: writeToDo)
            } label: {
                Label { Text(.tabToday) } icon: { Image(systemName: "sun.max") }
            }
            Tab(value: Screen.toDos) {
                ToDosView(model: today, isWriting: $isWritingToDo)
            } label: {
                Label { Text(.todosTitle) } icon: { Image(systemName: "checklist") }
            }
            Tab(value: Screen.habits) {
                HabitsView(model: today, now: now)
            } label: {
                Label { Text(.habitsTitle) } icon: { Image(systemName: "repeat") }
            }
        }
    }

    /// Not with a `TimelineView`: every clock from the system inside it would draw all tabs again for every frame.
    private func redraw(after shown: Moment) async {
        guard scenePhase != .background else { return }
        while !Task.isCancelled {
            do { try await Task.sleep(towards: blocking.moment(at: .now).changesAt) } catch { return }
            if blocking.moment(at: .now) != shown { redraws += 1 }
        }
    }

    private func scenePhaseChanged(from previous: ScenePhase, to phase: ScenePhase) {
        switch phase {
        case .active:
            blocking.refresh()
            today.refresh()
        // Not when iOS starts the app there: nobody has left, and before the first unlock the data may not be readable yet.
        case .background where previous != .background:
            today.leave()
            blocking.leave()
            // Whoever comes back from the shield should land on Today, not in one of the lists.
            if blocking.isProtecting { screen = .today }
        default:
            break
        }
    }

    private func writeToDo() {
        isWritingToDo = true
        screen = .toDos
    }
}

#if DEBUG
#Preview("First start") {
    RootView(
        onboarding: DebugScene.makeOnboarding(isDone: false), blocking: DebugScene.firstStart.makeBlocking(),
        today: DebugScene.makeToday())
}
#Preview("Setup") { RootView(onboarding: DebugScene.makeOnboarding(), blocking: DebugScene.setup.makeBlocking(), today: DebugScene.makeToday()) }
#Preview("Ready") { RootView(onboarding: DebugScene.makeOnboarding(), blocking: DebugScene.ready.makeBlocking(), today: DebugScene.makeToday()) }
#Preview("Reached") {
    RootView(onboarding: DebugScene.makeOnboarding(), blocking: DebugScene.ready.makeBlocking(reached: .example), today: DebugScene.makeToday())
}
#Preview("To-dos") { RootView(onboarding: DebugScene.makeOnboarding(), blocking: DebugScene.ready.makeBlocking(), today: DebugScene.makeToday(.many)) }
#Preview("Session") { RootView(onboarding: DebugScene.makeOnboarding(), blocking: DebugScene.session.makeBlocking(), today: DebugScene.makeToday(.few)) }
#Preview("Pause") { RootView(onboarding: DebugScene.makeOnboarding(), blocking: DebugScene.pause.makeBlocking(), today: DebugScene.makeToday(.few)) }
#Preview("Limit") { RootView(onboarding: DebugScene.makeOnboarding(), blocking: DebugScene.limit.makeBlocking(), today: DebugScene.makeToday()) }
#endif
