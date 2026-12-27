import AufblickCore
import FamilyControls
import SwiftUI

/// The home screen, and what the shield opens when someone reaches for a protected app: Waddle, the user's
/// own to-dos, a few things that would feel good right now, and only then the way into the apps.
struct TodayView: View {
    let blocking: BlockingModel
    let today: TodayModel
    let status: BlockingStatus
    let now: Date
    /// Leads to the whole list, on request ready to write in.
    let onOpenToDos: (_ writing: Bool) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isChoosingApps = false
    @State private var authorizationFailed = false
    @State private var isPickingSession = false
    @State private var isConfirmingPass = false
    @State private var startFailed = false
    @State private var scroll = ScrollPosition(edge: .top)
    @State private var heroHeight = CGFloat.infinity
    @State private var skyIsGone = false

    var body: some View {
        content
            .onChange(of: scenePhase) { _, phase in
                guard phase == .background else { return }
                // Whoever comes back from the shield should land on the first row, not in an old dialog. This isn't
                // the user's decision, so it doesn't end what they reached for.
                isPickingSession = false
                isConfirmingPass = false
                isChoosingApps = false
                scroll.scrollTo(edge: .top)
            }
            .familyActivityPicker(isPresented: $isChoosingApps, selection: Bindable(blocking.protection).selection)
            .onChange(of: isChoosingApps) { _, isOpen in
                // The picker writes every tap. The shield only needs the final choice.
                if !isOpen { blocking.refresh() }
            }
            .alert(Text(.setupFailedTitle), isPresented: $authorizationFailed) {
            } message: {
                Text(.setupFailedMessage)
            }
            .sheet(isPresented: sessionPicker) {
                SessionPicker(
                    choices: blocking.choices(at: .now), preselected: blocking.state.lastChosenMinutes,
                    reach: blocking.reach(at: .now)
                ) { minutes in
                    isPickingSession = false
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

    /// Only the user closes the picker through this binding, with "Not Now" or by swiping it down. Whatever closes it
    /// in code sets `isPickingSession` itself.
    private var sessionPicker: Binding<Bool> {
        Binding { @MainActor in
            isPickingSession
        } set: { @MainActor isOpen in
            guard isPickingSession, !isOpen else { return }
            isPickingSession = false
            withAnimation(reduceMotion ? nil : .default) { blocking.decideAgainstApps() }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 24) {
                HorizonHero(
                    status: blocking.isProtecting ? status : nil, state: blocking.state,
                    finished: today.justFinished, isBusy: today.plan(at: now) != nil)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heroHeight = $0 }
                Group {
                    if blocking.isProtecting {
                        OfferSection(
                            model: today, now: now,
                            onStart: start,
                            onFinish: { celebrate(today.finish) },
                            onCheck: { id in celebrate { today.check(id) } },
                            onAdd: add,
                            onShowToDos: { onOpenToDos(false) })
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
        .scrollDismissesKeyboard(.interactively)
        .onScrollGeometryChange(for: Bool.self) { [heroHeight] geometry in
            geometry.contentOffset.y + geometry.contentInsets.top >= heroHeight
        } action: { _, isGone in
            skyIsGone = isGone
        }
        .overlay(alignment: .top) {
            // Without the sky behind it, text would run into the clock.
            if skyIsGone { Color.clear.frame(height: 0).background(.bar, ignoresSafeAreaEdges: .top) }
        }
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

    private func start(_ offer: Offer) {
        withAnimation(reduceMotion ? nil : .default) {
            today.start(offer)
            blocking.decideAgainstApps()
            scroll.scrollTo(edge: .top)
        }
        if case .idea(let idea) = offer, idea.opensToDos { onOpenToDos(true) }
    }

    /// Waddle celebrates at the top, so that's where the screen goes. VoiceOver hears it.
    private func celebrate(_ finish: () -> Void) {
        withAnimation(reduceMotion ? nil : .default) {
            finish()
            scroll.scrollTo(edge: .top)
        }
        AccessibilityNotification.Announcement(String(localized: .ideasFinishedTitle)).post()
    }

    private func add(_ text: String) {
        withAnimation(reduceMotion ? nil : .default) {
            // The first to-do opens the list at the top, so that's where to look.
            if today.agenda.toDos.open.isEmpty { scroll.scrollTo(edge: .top) }
            today.add(text)
        }
        AccessibilityNotification.Announcement(String(localized: .todosAdded)).post()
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
