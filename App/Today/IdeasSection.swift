import AufblickCore
import SwiftUI

/// The heart of the Today screen: a few things that fit the user's energy and the time of day.
struct IdeasSection: View {
    let model: TodayModel
    let now: Date

    @State private var selected: IdeaID?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let plan = model.plan(at: now) {
                PlanCard(plan: plan, onFinish: model.finish, onCancel: model.cancel)
            } else {
                EnergyPicker(energy: model.energy(at: now), onSelect: model.setEnergy)
                offer
            }
            if model.doneCount(at: now) > 0 {
                Label {
                    Text(.ideasDoneToday(count: model.doneCount(at: now)))
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                }
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
            }
        }
        .sensoryFeedback(.success, trigger: model.doneCount(at: now)) { $1 > $0 }
    }

    private var offer: some View {
        let ideas = model.ideas(at: now)
        // The first idea is open until the user looks at another one.
        let open = ideas.first { $0.id == selected } ?? ideas.first
        return VStack(alignment: .leading, spacing: 12) {
            Text(.ideasTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if ideas.isEmpty {
                Text(.ideasEmpty).foregroundStyle(Theme.secondaryText)
            } else {
                VStack(spacing: 0) {
                    ForEach(ideas) { idea in
                        IdeaRow(idea: idea, isOpen: idea == open) {
                            selected = idea.id
                        } onStart: {
                            model.start(idea.id)
                        }
                        if idea != ideas.last { Divider().padding(.leading, 56) }
                    }
                }
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
            }
            if model.hasOtherIdeas(at: now) {
                Button(action: model.showOtherIdeas) {
                    Label {
                        Text(.ideasShowOthers)
                    } icon: {
                        Image(systemName: "arrow.trianglehead.2.clockwise")
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .accessibilityIdentifier("otherIdeas")
            }
        }
    }
}

/// One idea. Only the open one shows its reason and its button, so there's one thing to decide at a time.
private struct IdeaRow: View {
    let idea: Idea
    let isOpen: Bool
    let onOpen: () -> Void
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: onOpen) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    IdeaIcon(idea: idea)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(idea.id.title)
                            .font(isOpen ? .headline : .body)
                        if isOpen {
                            Text(idea.id.reason)
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOpen ? .isSelected : [])
            if isOpen {
                PrimaryButton(.ideasStart, action: onStart)
                    .accessibilityIdentifier("startIdea")
                    .padding(.bottom, 4)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, isOpen ? 12 : 6)
    }
}

/// What the user is doing right now, instead of a list with more offers.
private struct PlanCard: View {
    let plan: TodayState.Plan
    let onFinish: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(.planTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 16) {
                if let idea = IdeaCatalog.idea(plan.idea) {
                    Text(idea.id.title)
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                    if let minutes = idea.minutes {
                        let end = plan.startedAt.addingTimeInterval(Double(minutes) * 60)
                        Text(timerInterval: plan.startedAt...end, countsDown: true)
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            .monospacedDigit()
                    }
                }
                PrimaryButton(.planDone, action: onFinish)
                    .accessibilityIdentifier("finishIdea")
                Button(.pickerCancel, action: onCancel)
                    .frame(minHeight: 44)
            }
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
    }
}

private struct EnergyPicker: View {
    let energy: Energy?
    let onSelect: (Energy) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Three words don't fit next to each other at the largest text sizes.
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        VStack(alignment: .leading, spacing: 12) {
            Text(.energyTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            layout {
                ForEach(Energy.allCases, id: \.self) { option in
                    ChoiceTile(title: String(localized: option.title), isSelected: option == energy) { onSelect(option) }
                }
            }
        }
    }
}

private struct IdeaIcon: View {
    let idea: Idea
    @ScaledMetric private var width = 28

    var body: some View {
        Image(systemName: idea.symbol)
            .foregroundStyle(.tint)
            .frame(width: width)
            .accessibilityHidden(true)
    }
}

private extension Energy {
    var title: LocalizedStringResource {
        switch self {
        case .low: .energyLow
        case .medium: .energyMedium
        case .high: .energyHigh
        }
    }
}
