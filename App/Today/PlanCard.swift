import AufblickCore
import SwiftUI

/// What the user is doing right now, instead of a list with more offers.
struct PlanCard: View {
    let plan: TodayState.Plan
    let onFinish: () -> Void
    let onCancel: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(.planTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 16) {
                Text(plan.offer.title)
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    // A very long to-do would push the button off the screen.
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 3)
                if let end {
                    Text(timerInterval: plan.startedAt...end, countsDown: true)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .monospacedDigit()
                }
                PrimaryButton(.planDone, action: onFinish)
                    .accessibilityIdentifier("finish")
                QuietButton(.pickerCancel, action: onCancel)
            }
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
    }

    /// Only some ideas have a duration. A to-do takes as long as it takes.
    private var end: Date? {
        guard case .idea(let id) = plan.offer, let minutes = IdeaCatalog.idea(id)?.minutes else { return nil }
        return plan.startedAt.addingTimeInterval(Double(minutes) * 60)
    }
}
