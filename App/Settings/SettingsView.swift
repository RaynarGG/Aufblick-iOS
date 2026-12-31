import AufblickCore
import SwiftUI

nonisolated enum SettingsPage: Hashable {
    case interests, hiddenIdeas, howItWorks, helpAndPrivacy
}

/// What someone sets once and rarely touches again, and what they may want to look up.
struct SettingsView: View {
    let blocking: BlockingModel
    let today: TodayModel
    let now: Date
    /// Only counts once the settings close, so a slip is easily undone. A budget that ends the day also needs a yes.
    @Binding var budget: Int
    /// The page that is open, because Today leads straight to one of them.
    @Binding var path: [SettingsPage]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var wantsToChooseApps = false
    @State private var isAskingToEndDay = false

    private var lock: SettingsLock? { blocking.settingsLock(at: now) }
    private var endsToday: Bool { lock == nil && blocking.wouldBeSpent(withBudget: budget, at: now) }

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                Section {
                    budgetRow
                    Button(isSure ? .setupChangeApps : .setupChooseApps) { wantsToChooseApps = true }
                        // Without the permission it's also the way to give it back.
                        .disabled(blocking.isProtecting && !blocking.canChooseApps(at: now))
                        .accessibilityIdentifier("chooseAppsInSettings")
                } footer: {
                    Text(verbatim: note)
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityIdentifier("settingsNote")
                }
                Section {
                    NavigationLink(value: SettingsPage.interests) { Text(.interestsTitle) }
                    if !today.hidden.isEmpty {
                        NavigationLink(value: SettingsPage.hiddenIdeas) { Text(.ideasHiddenTitle) }
                    }
                }
                Section {
                    NavigationLink(value: SettingsPage.howItWorks) { Text(.howTitle) }
                    NavigationLink(value: SettingsPage.helpAndPrivacy) { Text(.helpAndPrivacyTitle) }
                }
            }
            .navigationDestination(for: SettingsPage.self) { page in
                switch page {
                case .interests: InterestsPage(model: today)
                case .hiddenIdeas:
                    // Today leads straight here, and the way back shouldn't lead through settings that nobody opened.
                    HiddenIdeasPage(model: today).toolbar { done }
                case .howItWorks: InfoPage.howItWorks
                case .helpAndPrivacy: InfoPage.helpAndPrivacy
                }
            }
            .navigationTitle(Text(.settingsTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { done }
        }
        .appChooser(isRequested: $wantsToChooseApps, blocking: blocking)
        // Swiping down would skip the question.
        .interactiveDismissDisabled(endsToday)
        .alert(Text(.settingsEndDayTitle), isPresented: $isAskingToEndDay) {
            Button(.settingsEndDayAction, role: .destructive) {
                blocking.changeBudget(to: budget, confirmed: true)
                dismiss()
            }
            Button(.settingsEndDayCancel, role: .cancel) {}
        } message: {
            Text(.settingsEndDayMessage(used: minutesText(blocking.usedMinutes(at: now)), budget: minutesText(budget)))
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { isAskingToEndDay = false }
        }
        .onChange(of: endsToday) { _, endsToday in
            // The note changes below the stepper, where VoiceOver isn't looking, and the stepper speaks at the same moment.
            if endsToday { announce(endsTodayNote) }
        }
    }

    private var done: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button(.settingsDone) {
                if endsToday { isAskingToEndDay = true } else { dismiss() }
            }
        }
    }

    /// While the budget can't change, it's plain information: a stepper that is off looks the same as one that works.
    /// At the largest text sizes the texts get the whole width.
    private var budgetRow: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(.settingsBudget)
                Text(minutesText(budget))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settingsBudget")
            .accessibilityHidden(lock == nil) // The stepper says both.
            if lock == nil {
                Stepper(value: $budget, in: SessionRules.budgets, step: SessionRules.budgetStep) {
                    Text(.settingsBudget)
                }
                .labelsHidden()
                .accessibilityValue(Text(verbatim: minutesText(budget)))
            }
        }
    }

    private var note: String {
        // A budget that ends the day comes first, because that can't be taken back.
        if endsToday { return String(localized: endsTodayNote) }
        if blocking.protection.lostPermission { return doubtsNote(.setupLost) }
        if let chooseAgain = blocking.protection.chooseAgainNote { return doubtsNote(chooseAgain) }
        return switch lock {
        case .untilBreakEnds(let end): String(localized: .settingsLockedByBreak(time: time(end)))
        case .untilTomorrow: String(localized: .settingsLockedByBudget)
        case nil: String(localized: .settingsBudgetNote)
        }
    }

    private var endsTodayNote: LocalizedStringResource {
        .settingsBudgetEndsToday(minutes: minutesText(blocking.usedMinutes(at: now)))
    }

    /// Whether Aufblick knows that apps are protected.
    private var isSure: Bool { blocking.isProtecting && !blocking.protection.shouldChooseAgain }

    /// Maybe nothing is protected now, so this doesn't speak of a break. But the budget stays as it is until that would be
    /// over.
    private func doubtsNote(_ doubts: LocalizedStringResource) -> String {
        let doubts = String(localized: doubts)
        return switch lock {
        case .untilBreakEnds(let end): doubts + " " + String(localized: .settingsBudgetLockedUntil(time: time(end)))
        case .untilTomorrow: doubts + " " + String(localized: .settingsBudgetLockedUntilTomorrow)
        case nil: doubts
        }
    }

    private func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }
}

#if DEBUG
#Preview("Ready") {
    @Previewable @State var path: [SettingsPage] = []
    SettingsView(
        blocking: DebugScene.ready.makeBlocking(), today: DebugScene.makeToday(), now: .now, budget: .constant(45),
        path: $path)
}
#Preview("Break") {
    @Previewable @State var path: [SettingsPage] = []
    SettingsView(
        blocking: DebugScene.pause.makeBlocking(), today: DebugScene.makeToday(), now: .now, budget: .constant(45),
        path: $path)
}
#endif
