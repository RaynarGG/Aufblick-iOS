import AufblickCore
import SwiftUI

/// The heart of the Today screen: the user's own to-dos, then a few ideas that fit the moment.
///
/// Both lists share one open row with the one main button. It starts at the very first row, so there's
/// always one clear thing to do, with or without to-dos. The first card ends with a free line to write in.
struct OfferSection: View {
    let model: TodayModel
    let now: Date
    let onStart: (Offer) -> Void
    let onFinish: () -> Void
    let onCheck: (ToDo.ID) -> Void
    let onAdd: (String) -> Void
    let onShowToDos: () -> Void

    @FocusState private var isAdding: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let plan = model.plan(at: now) {
                PlanCard(plan: plan, onFinish: onFinish, onCancel: model.cancel)
            } else {
                if model.toDoTrouble == .unreadable {
                    // Without it, someone would think that their to-dos are gone.
                    ToDoNotice(trouble: .unreadable)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
                }
                if hasToDos { toDos }
                EnergyPicker(energy: model.energy(at: now), onSelect: model.setEnergy)
                ideas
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
    }

    private var hasToDos: Bool { !model.agenda.toDosOnToday.isEmpty }

    private var toDos: some View {
        let count = model.agenda.toDos.open.count
        return VStack(alignment: .leading, spacing: 12) {
            Text(.todosOnToday)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(model.agenda.toDosOnToday) { toDo in
                    row(Offer(toDo)) {
                        CheckButton(toDo: toDo) { onCheck(toDo.id) }
                    }
                    Divider().padding(.leading, 56)
                }
                AddToDoField(prompt: .todosAdd, isFocused: $isAdding, onAdd: onAdd)
            }
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
            if count > Agenda.toDoCount {
                QuietButton(.todosShowAll(count: count), action: onShowToDos)
                    .accessibilityIdentifier("allToDos")
            }
        }
    }

    private var ideas: some View {
        let ideas = model.ideas(at: now)
        return VStack(alignment: .leading, spacing: 12) {
            Text(.ideasTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if ideas.isEmpty {
                Text(.ideasEmpty).foregroundStyle(Theme.secondaryText)
            }
            if !ideas.isEmpty || !hasToDos {
                VStack(spacing: 0) {
                    ForEach(ideas) { idea in
                        row(.idea(idea.id), reason: idea.id.reason) { IdeaIcon(idea: idea) }
                        if idea != ideas.last || !hasToDos { Divider().padding(.leading, 56) }
                    }
                    // Without a list there's no empty one to look at, just room for a thought of one's own.
                    if !hasToDos {
                        AddToDoField(prompt: .todosAddOwn, isFocused: $isAdding, onAdd: onAdd)
                    }
                }
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
            }
            if model.hasOtherIdeas(at: now) {
                QuietButton(.ideasShowOthers, symbol: "arrow.trianglehead.2.clockwise", action: model.showOtherIdeas)
                    .accessibilityIdentifier("otherIdeas")
            }
        }
    }

    private func row(
        _ offer: Offer, reason: LocalizedStringResource? = nil, @ViewBuilder icon: () -> some View
    ) -> some View {
        OfferRow(
            title: offer.title, reason: reason, isOpen: model.openOffer(at: now)?.id == offer.id,
            onOpen: { model.open(offer) }, onStart: { onStart(offer) }, icon: icon)
    }
}

/// One thing to do. Only the open one shows its reason and its button, so there's one thing to decide at a time.
private struct OfferRow<Icon: View>: View {
    let title: String
    let reason: LocalizedStringResource?
    let isOpen: Bool
    let onOpen: () -> Void
    let onStart: () -> Void
    @ViewBuilder let icon: Icon

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                icon
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(isOpen ? .headline : .body)
                            // A very long to-do would push everything else off the screen.
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 3)
                        if isOpen, let reason {
                            Text(reason)
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOpen ? .isSelected : [])
            }
            if isOpen {
                PrimaryButton(.ideasStart, action: onStart)
                    .accessibilityIdentifier("start")
                    .padding(.bottom, 4)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, isOpen ? 12 : 6)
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
