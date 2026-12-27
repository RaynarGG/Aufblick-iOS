import AufblickCore
import SwiftUI

/// What someone sets once and rarely touches again, and what they may want to look up.
struct SettingsView: View {
    let blocking: BlockingModel
    let now: Date
    /// Only counts once the settings close. A smaller budget can end the day, and until then a slip is easily undone.
    @Binding var budget: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var wantsToChooseApps = false

    private var lock: SettingsLock? { blocking.settingsLock(at: now) }
    private var endsToday: Bool { lock == nil && blocking.wouldBeSpent(withBudget: budget, at: now) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    budgetRow
                    Button(blocking.isProtecting ? .setupChangeApps : .setupChooseApps) { wantsToChooseApps = true }
                        .disabled(!blocking.canChooseApps(at: now))
                        .accessibilityIdentifier("chooseAppsInSettings")
                } footer: {
                    Text(note)
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityIdentifier("settingsNote")
                }
                Section {
                    NavigationLink { InfoPage.howItWorks } label: { Text(.howTitle) }
                    NavigationLink { InfoPage.privacy } label: { Text(.privacyTitle) }
                }
            }
            .navigationTitle(Text(.settingsTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(.settingsDone) { dismiss() }
                }
            }
        }
        .appChooser(isRequested: $wantsToChooseApps, blocking: blocking)
        .onChange(of: endsToday) { _, endsToday in
            // The note changes below the stepper, where VoiceOver isn't looking.
            if endsToday { AccessibilityNotification.Announcement(String(localized: note)).post() }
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

    private var note: LocalizedStringResource {
        switch lock {
        case .untilBreakEnds(let end):
            .settingsLockedByBreak(time: end.formatted(date: .omitted, time: .shortened))
        case .untilTomorrow:
            .settingsLockedByBudget
        case nil:
            endsToday
                ? .settingsBudgetEndsToday(minutes: minutesText(blocking.usedMinutes(at: now))) : .settingsBudgetNote
        }
    }
}

#if DEBUG
#Preview("Ready") { SettingsView(blocking: DebugScene.ready.makeBlocking(), now: .now, budget: .constant(45)) }
#Preview("Break") { SettingsView(blocking: DebugScene.pause.makeBlocking(), now: .now, budget: .constant(45)) }
#endif
