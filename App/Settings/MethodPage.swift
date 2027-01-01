import AufblickCore
import SwiftUI

/// What opening a protected app leads to, and the one number that belongs to it: the budget, or the time until the next reminder.
///
/// Not a `Form`: with large text the number leaves the screen, and a list then drops its rows, also for the Dynamic Type audit.
struct MethodPage: View {
    let blocking: BlockingModel
    let now: Date
    /// Only counts once the settings close.
    @Binding var settings: BlockingSettings

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var lock: SettingsLock? { blocking.settingsLock(at: now) }
    private var endsToday: Bool { lock == nil && blocking.wouldBeSpent(with: settings, at: now) }
    /// The apps are open until the next reminder, and a session would have to open them again.
    private var closesApps: Bool {
        guard case .untilReminder = blocking.status(at: now) else { return false }
        return blocking.isProtecting && settings.method == .chooseTime
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(spacing: 0) {
                    ForEach(BlockingMethod.allCases, id: \.self) { method in
                        if method != BlockingMethod.allCases.first { Divider().padding(.leading, 16) }
                        MethodRow(method: method, isChosen: method == settings.method, isLocked: lock != nil) {
                            settings.method = method
                        }
                    }
                }
                .settingsCard()
                VStack(alignment: .leading, spacing: 8) {
                    number.padding(16).settingsCard()
                    Text(verbatim: note)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.horizontal, 16)
                        .accessibilityIdentifier("methodNote")
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(Text(.methodTitle))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: endsToday) { _, endsToday in
            // The note changes below the rows, where VoiceOver isn't looking, and the stepper speaks at the same moment.
            if endsToday { announce(blocking.endsTodayNote(at: now)) }
        }
        .onChange(of: closesApps) { _, closesApps in
            if closesApps, !endsToday { announce(.methodClosesApps) }
        }
    }

    @ViewBuilder
    private var number: some View {
        switch settings.method {
        case .chooseTime:
            row(.settingsBudget, minutes: settings.dailyBudgetMinutes) {
                Stepper(value: $settings.dailyBudgetMinutes, in: SessionRules.budgets, step: SessionRules.budgetStep) {
                    Text(.settingsBudget)
                }
            }
        case .reminders:
            row(.reminderInterval, minutes: settings.reminderMinutes) {
                Stepper(
                    label: { Text(.reminderInterval) }, onIncrement: step(longer: true), onDecrement: step(longer: false))
            }
        }
    }

    /// `nil` at the shortest and the longest time, so iOS shows that it ends there.
    private func step(longer: Bool) -> (() -> Void)? {
        guard let minutes = settings.reminder(longer: longer) else { return nil }
        return { settings.reminderMinutes = minutes }
    }

    /// While the settings are locked, it's plain information: a stepper that is off looks the same as one that works.
    /// At the largest text sizes the texts get the whole width.
    private func row<Control: View>(
        _ title: LocalizedStringResource, minutes: Int, @ViewBuilder stepper: () -> Control
    ) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(minutesText(minutes))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("methodMinutes")
            .accessibilityHidden(lock == nil) // The stepper says both.
            if lock == nil {
                stepper()
                    .labelsHidden()
                    .accessibilityValue(Text(verbatim: minutesText(minutes)))
            }
        }
    }

    private var note: String {
        // What ends the day comes first, because that can't be taken back.
        if endsToday { return String(localized: blocking.endsTodayNote(at: now)) }
        if let lock { return lock.note(isSure: blocking.knowsAppsAreProtected) }
        if closesApps { return String(localized: .methodClosesApps) }
        return switch settings.method {
        case .chooseTime: String(localized: .settingsBudgetNote)
        case .reminders: String(localized: .reminderIntervalNote)
        }
    }
}

/// A method with one sentence about it. While the settings are locked, it's plain information, like the number below.
private struct MethodRow: View {
    let method: BlockingMethod
    let isChosen: Bool
    let isLocked: Bool
    let onChoose: () -> Void

    var body: some View {
        Group {
            if isLocked {
                content.accessibilityElement(children: .combine)
            } else {
                Button(action: onChoose) { content.contentShape(.rect) }.buttonStyle(.plain)
            }
        }
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier(method.rawValue)
    }

    private var content: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(method.title)
                Text(method.detail)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Always there, so that no text moves.
            Image(systemName: "checkmark")
                .fontWeight(.semibold)
                .foregroundStyle(.tint)
                .opacity(isChosen ? 1 : 0)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
    }
}

private extension View {
    func settingsCard() -> some View {
        background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }
}

extension BlockingMethod {
    var title: LocalizedStringResource {
        switch self {
        case .chooseTime: .methodChooseTimeTitle
        case .reminders: .methodRemindersTitle
        }
    }

    fileprivate var detail: LocalizedStringResource {
        switch self {
        case .chooseTime: .methodChooseTimeDetail
        case .reminders: .methodRemindersDetail
        }
    }
}

extension SettingsLock {
    /// Why nothing can change, and until when. Without being sure that anything is protected, it doesn't speak of a break.
    /// But method and budget stay as they are until that would be over.
    func note(isSure: Bool) -> String {
        switch self {
        case .untilBreakEnds(let end):
            let time = end.formatted(date: .omitted, time: .shortened)
            return String(localized: isSure ? .settingsLockedByBreak(time: time) : .settingsBudgetLockedUntil(time: time))
        case .untilTomorrow:
            return String(localized: isSure ? .settingsLockedByBudget : .settingsBudgetLockedUntilTomorrow)
        }
    }
}

extension BlockingModel {
    var knowsAppsAreProtected: Bool { isProtecting && !protection.shouldChooseAgain }

    func endsTodayNote(at now: Date) -> LocalizedStringResource {
        .settingsBudgetEndsToday(minutes: minutesText(usedMinutes(at: now)))
    }
}

#if DEBUG
#Preview("Choose a Time") {
    @Previewable @State var settings = BlockingSettings()
    NavigationStack { MethodPage(blocking: DebugScene.ready.makeBlocking(), now: .now, settings: $settings) }
}
#Preview("Reminders") {
    @Previewable @State var settings = BlockingSettings(method: .reminders)
    NavigationStack { MethodPage(blocking: DebugScene.ready.makeBlocking(), now: .now, settings: $settings) }
}
#Preview("Locked") {
    @Previewable @State var settings = BlockingSettings()
    NavigationStack { MethodPage(blocking: DebugScene.pause.makeBlocking(), now: .now, settings: $settings) }
}
#endif
