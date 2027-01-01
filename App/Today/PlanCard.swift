import AufblickCore
import SwiftUI

/// What the user is doing right now or wants to do after the session, instead of a list with more offers.
struct PlanCard: View {
    let plan: TodayState.Plan
    let phase: TodayState.Plan.Phase
    let onStart: () -> Void
    let onFinish: () -> Void
    let onCancel: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(phase == .later ? .planAfterwards : .planTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 16) {
                Text(plan.offer.title)
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    // A very long to-do would push the button off the screen.
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 3)
                if phase == .underWay {
                    if let countdown {
                        CountdownText(countdown: countdown).accessibilityIdentifier("planCountdown")
                    }
                    PrimaryButton(.planDone, action: onFinish)
                        .accessibilityIdentifier("finish")
                } else {
                    // Its countdown only runs once someone is really there. Nobody has to wait for the end of the session.
                    PrimaryButton(.planStart, action: onStart)
                        .accessibilityIdentifier("startPlan")
                }
                QuietButton(.pickerCancel, action: onCancel)
            }
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
    }

    /// Only some ideas have a duration. A to-do or habit takes as long as it takes.
    private var countdown: Countdown? {
        guard case .idea(let id) = plan.offer, let minutes = IdeaCatalog.idea(id)?.minutes else { return nil }
        return Countdown(from: plan.startedAt, to: plan.startedAt.addingTimeInterval(Double(minutes) * 60))
    }
}
