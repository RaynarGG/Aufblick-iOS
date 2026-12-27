import AufblickCore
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
    @State private var wantsToChooseApps = false
    @State private var isShowingSettings = false
    /// What the settings show. It becomes the real one when they close.
    @State private var budget = 0
    @State private var isPickingSession = false
    /// Tells apart who closes the picker. Only "Not Now" and swiping it down are a decision against the apps.
    @State private var pickerClosesInCode = false
    @State private var isConfirmingPass = false
    @State private var startFailed = false
    @State private var scroll = ScrollPosition(edge: .top)

    var body: some View {
        NavigationStack { content }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .background else { return }
                // Whoever comes back from the shield should land on the first row, not in an old dialog.
                closePicker()
                isConfirmingPass = false
                isShowingSettings = false
                scroll.scrollTo(edge: .top)
            }
            .appChooser(isRequested: $wantsToChooseApps, blocking: blocking)
            .sheet(isPresented: $isShowingSettings) {
                SettingsView(blocking: blocking, now: now, budget: $budget)
            }
            .onChange(of: isShowingSettings) { _, isOpen in
                // However they were closed, also by leaving the app.
                if !isOpen { blocking.changeBudget(to: budget) }
            }
            .sheet(isPresented: $isPickingSession) {
                SessionPicker(
                    choices: blocking.choices(at: .now), preselected: blocking.state.lastChosenMinutes,
                    reach: blocking.reach(at: .now)
                ) { minutes in
                    closePicker()
                    attempt { try blocking.startSession(minutes: minutes) }
                }
            }
            .onChange(of: isPickingSession) { _, isOpen in
                if isOpen {
                    pickerClosesInCode = false
                } else if !pickerClosesInCode {
                    withAnimation(reduceMotion ? nil : .default) { blocking.decideAgainstApps() }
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

    private var content: some View {
        ScrollView {
            VStack(spacing: 24) {
                HorizonHero(
                    status: blocking.isProtecting ? status : nil, state: blocking.state,
                    finished: today.justFinished, isBusy: today.plan(at: now) != nil)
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
                            onUsePass: { isConfirmingPass = true })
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
        .hardTopEdge()
        .background(Color(.systemGroupedBackground))
        // Without a title, because Waddle's line is one.
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: showSettings) {
                    Label { Text(.settingsTitle) } icon: { Image(systemName: "gearshape") }
                }
                .accessibilityIdentifier("settings")
            }
        }
        .sensoryFeedback(.impact, trigger: status.appsAreOpen)
    }

    private var setup: some View {
        VStack(spacing: 24) {
            PrimaryButton(.setupChooseApps) { wantsToChooseApps = true }
                .accessibilityIdentifier("chooseApps")
            Text(.setupPrivacy)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
        }
    }

    private func showSettings() {
        budget = blocking.state.dailyBudgetMinutes
        isShowingSettings = true
    }

    private func closePicker() {
        pickerClosesInCode = true
        isPickingSession = false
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

    private func attempt(_ change: () throws -> Void) {
        do { try change() } catch { startFailed = true }
    }
}

private extension View {
    /// At the top the bar lets the sky through. Once something scrolls below it, the bar covers it: with the soft edge
    /// that iOS 26 chooses by itself, large text still runs through the clock.
    @ViewBuilder
    func hardTopEdge() -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectStyle(.hard, for: .top)
        } else {
            self
        }
    }
}
