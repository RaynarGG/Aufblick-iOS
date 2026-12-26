import AufblickCore
import FamilyControls
import SwiftUI

/// The home screen, and what the shield opens when someone reaches for a protected app: Waddle, a few
/// things that would feel good right now, and only then the way into the apps.
struct TodayView: View {
    let blocking: BlockingModel
    let today: TodayModel

    @Environment(\.scenePhase) private var scenePhase
    @State private var isChoosingApps = false
    @State private var authorizationFailed = false
    @State private var isPickingSession = false
    @State private var isConfirmingPass = false
    @State private var startFailed = false
    @State private var scroll = ScrollPosition(edge: .top)

    var body: some View {
        TimelineView(.explicit(blocking.statusChanges(after: .now))) { context in
            // The timeline can hand out a date slightly in the past; the current time decides.
            let now = max(context.date, .now)
            let status = blocking.status(at: now)
            content(status: status, now: now)
                // The break is night: the whole screen goes dark with the sky, and the clock stays readable.
                .preferredColorScheme(blocking.isProtecting && status.isNight ? .dark : DebugAppearance.colorScheme)
        }
        .onChange(of: scenePhase, initial: true, scenePhaseChanged)
        .familyActivityPicker(isPresented: $isChoosingApps, selection: Bindable(blocking.protection).selection)
        .onChange(of: isChoosingApps) { _, isOpen in
            // The picker writes every tap. The shield only needs the final choice.
            if !isOpen { blocking.refresh() }
        }
        .alert(Text(.setupFailedTitle), isPresented: $authorizationFailed) {
        } message: {
            Text(.setupFailedMessage)
        }
        .sheet(isPresented: $isPickingSession) {
            SessionPicker(choices: blocking.choices(at: .now), preselected: blocking.state.lastChosenMinutes) { minutes in
                attempt { try blocking.startSession(minutes: minutes) }
            }
        }
        .confirmationDialog(Text(.emergencyConfirmTitle), isPresented: $isConfirmingPass, titleVisibility: .visible) {
            Button(.emergencyConfirmAction(minutes: minutesText(SessionRules.emergencyPassMinutes))) {
                attempt { try blocking.useEmergencyPass() }
            }
        } message: {
            Text(.emergencyConfirmMessage)
        }
        .alert(Text(.focusStartFailedTitle), isPresented: $startFailed) {
        } message: {
            Text(.focusStartFailedMessage)
        }
    }

    private func content(status: BlockingStatus, now: Date) -> some View {
        ScrollView {
            VStack(spacing: 24) {
                HorizonHero(
                    status: blocking.isProtecting ? status : nil, state: blocking.state,
                    finished: today.justFinished, isBusy: today.plan(at: now) != nil)
                Group {
                    if blocking.isProtecting {
                        IdeasSection(model: today, now: now, onFinish: finishIdea)
                        AppsSection(
                            blocking: blocking, status: status, now: now,
                            onStart: { isPickingSession = true },
                            onUsePass: { isConfirmingPass = true },
                            onChangeApps: { isChoosingApps = true })
                    } else {
                        setup
                    }
                }
                .padding(.horizontal)
            }
            .padding(.bottom, 24)
        }
        .scrollPosition($scroll)
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(.systemGroupedBackground))
        .sensoryFeedback(.impact, trigger: status.appsAreOpen)
    }

    private var setup: some View {
        VStack(spacing: 24) {
            PrimaryButton(.setupChooseApps, action: chooseApps)
                .accessibilityIdentifier("chooseApps")
            Text(.setupPrivacy)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
        }
    }

    private func scenePhaseChanged(from _: ScenePhase, to phase: ScenePhase) {
        switch phase {
        case .active:
            blocking.refresh()
            today.refresh()
        case .background:
            // Whoever comes back from the shield should land on the ideas, not in an old dialog.
            isPickingSession = false
            isConfirmingPass = false
            isChoosingApps = false
            scroll.scrollTo(edge: .top)
            today.leave()
        default:
            break
        }
    }

    /// Waddle celebrates at the top, so that's where the screen goes. VoiceOver hears it.
    private func finishIdea() {
        today.finish()
        withAnimation { scroll.scrollTo(edge: .top) }
        AccessibilityNotification.Announcement(String(localized: .ideasFinishedTitle)).post()
    }

    private func chooseApps() {
        Task {
            do {
                if !blocking.protection.isAuthorized { try await blocking.protection.authorize() }
                isChoosingApps = true
            } catch {
                authorizationFailed = true
            }
        }
    }

    private func attempt(_ change: () throws -> Void) {
        do { try change() } catch { startFailed = true }
    }
}

#if DEBUG
#Preview("Setup") { TodayView(blocking: DebugScene.setup.makeBlocking(), today: DebugScene.makeToday()) }
#Preview("Ready") { TodayView(blocking: DebugScene.ready.makeBlocking(), today: DebugScene.makeToday()) }
#Preview("Session") { TodayView(blocking: DebugScene.session.makeBlocking(), today: DebugScene.makeToday()) }
#Preview("Pause") { TodayView(blocking: DebugScene.pause.makeBlocking(), today: DebugScene.makeToday()) }
#Preview("Limit") { TodayView(blocking: DebugScene.limit.makeBlocking(), today: DebugScene.makeToday()) }
#endif
