import AufblickCore
import SwiftUI

/// The way into the protected apps. It comes after the ideas and stays quiet, but it is never hidden.
struct AppsSection: View {
    let blocking: BlockingModel
    let status: BlockingStatus
    let now: Date
    let onStart: (Wait.Way) -> Void
    let onChooseAgain: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(.appsTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 16) {
                if let chooseAgain = blocking.protection.chooseAgainNote {
                    note(chooseAgain)
                    SecondaryButton(.setupChooseApps, action: onChooseAgain)
                        .accessibilityIdentifier("chooseApps")
                    Divider()
                }
                if blocking.state.method == .chooseTime { budget }
                action
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
    }

    /// Session minutes used today, against the budget the user set.
    private var budget: some View {
        let used = blocking.usedMinutes(at: now)
        let total = blocking.state.dailyBudgetMinutes
        return VStack(alignment: .leading, spacing: 8) {
            // Lowering the budget can leave more used than it allows. "30 of 15 min" would look broken.
            Text(used > total
                ? .budgetUsedToday(minutes: minutesText(used))
                : .budgetUsed(used: minutesText(used), budget: minutesText(total)))
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
            ProgressView(value: Double(min(used, total)), total: Double(max(total, 1)))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var action: some View {
        switch status {
        case .ready:
            start(.focusStartSession, .session)
        case .reminder:
            note(.reminderNote(minutes: minutesText(blocking.state.reminderMinutes)))
            start(.reminderGoOn, .reminder)
        case .untilReminder:
            note(.reminderHint)
        case .session(let end):
            if case .limitReached = blocking.status(at: end) { note(.sessionEndsDay) } else { note(.focusSessionHint) }
        case .emergency:
            note(.emergencyHint)
        case .pause, .limitReached:
            if blocking.isOpen(.emergencyPass, at: now) {
                SecondaryButton(.emergencyUse) { onStart(.emergencyPass) }
            } else {
                note(.emergencyUsedToday)
            }
        }
    }

    private func start(_ title: LocalizedStringResource, _ way: Wait.Way) -> some View {
        VStack(spacing: 12) {
            // Not during a break: next to the emergency pass it would advertise it.
            if let reach = blocking.reach(at: now) {
                ReachedLabel(reach: reach).accessibilityIdentifier("reached")
            }
            SecondaryButton(title) { onStart(way) }
                .accessibilityIdentifier("startSession")
        }
    }

    private func note(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Theme.secondaryText)
    }
}
