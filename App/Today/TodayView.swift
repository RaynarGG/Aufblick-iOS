import AufblickCore
import FamilyControls
import SwiftUI

/// The home screen: what the protected apps are doing right now, and the one thing to do about it.
struct FocusView: View {
    let model: FocusModel

    @Environment(\.scenePhase) private var scenePhase
    @State private var isChoosingApps = false
    @State private var authorizationFailed = false
    @State private var isPickingSession = false
    @State private var isConfirmingPass = false
    @State private var startFailed = false

    var body: some View {
        TimelineView(.explicit(model.statusChanges(after: .now))) { context in
            // The timeline can hand out a date slightly in the past; the current time decides.
            let now = max(context.date, .now)
            let status = model.status(at: now)
            content(status: status, now: now)
                // The break is night: the whole screen goes dark with the sky, and the clock stays readable.
                .preferredColorScheme(model.isProtecting && status.isNight ? .dark : DebugAppearance.colorScheme)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refresh() }
        }
        .familyActivityPicker(isPresented: $isChoosingApps, selection: Bindable(model.protection).selection)
        .onChange(of: isChoosingApps) { _, isOpen in
            // The picker writes every tap. The shield only needs the final choice.
            if !isOpen { model.refresh() }
        }
        .alert(Text(.setupFailedTitle), isPresented: $authorizationFailed) {
        } message: {
            Text(.setupFailedMessage)
        }
        .sheet(isPresented: $isPickingSession) {
            SessionPicker(choices: model.choices(at: .now), preselected: model.state.lastChosenMinutes) { minutes in
                attempt { try model.startSession(minutes: minutes) }
            }
        }
        .confirmationDialog(Text(.emergencyConfirmTitle), isPresented: $isConfirmingPass, titleVisibility: .visible) {
            Button(.emergencyConfirmAction(minutes: minutesText(SessionRules.emergencyPassMinutes))) {
                attempt { try model.useEmergencyPass() }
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
                HorizonHero(status: model.isProtecting ? status : nil, state: model.state)
                VStack(spacing: 24) {
                    if model.isProtecting {
                        action(for: status, now: now)
                        BudgetCard(used: model.usedMinutes(at: now), budget: model.state.dailyBudgetMinutes)
                        if model.protection.selection.count > 0, !status.appsAreOpen {
                            Button(.setupChangeApps) { isChoosingApps = true }
                        }
                    } else {
                        PrimaryButton(.setupChooseApps, action: chooseApps)
                            .accessibilityIdentifier("chooseApps")
                        Text(.setupPrivacy)
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal)
            }
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(.systemGroupedBackground))
        .sensoryFeedback(.impact, trigger: status.appsAreOpen)
    }

    @ViewBuilder
    private func action(for status: BlockingStatus, now: Date) -> some View {
        switch status {
        case .ready:
            PrimaryButton(.focusStartSession) { isPickingSession = true }
                .accessibilityIdentifier("startSession")
        case .session, .emergency:
            Text(.focusSessionHint)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
        case .pause, .limitReached:
            if model.canUseEmergencyPass(at: now) {
                Button(.emergencyUse) { isConfirmingPass = true }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
            } else {
                Text(.emergencyUsedToday)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
    }

    private func chooseApps() {
        Task {
            do {
                if !model.protection.isAuthorized { try await model.protection.authorize() }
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

/// Session minutes used today, against the budget the user set.
private struct BudgetCard: View {
    let used: Int
    let budget: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(.budgetTitle).font(.headline)
            ProgressView(value: Double(min(used, budget)), total: Double(max(budget, 1)))
                .accessibilityHidden(true)
            Text(.budgetUsed(used: minutesText(used), budget: minutesText(budget)))
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Setup") { FocusView(model: DebugScene.setup.makeModel()) }
#Preview("Ready") { FocusView(model: DebugScene.ready.makeModel()) }
#Preview("Session") { FocusView(model: DebugScene.session.makeModel()) }
#Preview("Pause") { FocusView(model: DebugScene.pause.makeModel()) }
#Preview("Limit") { FocusView(model: DebugScene.limit.makeModel()) }
#endif
