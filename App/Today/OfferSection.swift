import AufblickCore
import SwiftUI

/// The heart of the Today screen: what the user set out to do, or else a few ideas that fit the moment.
///
/// One idea is open and has the one main button, so there's always one clear thing to do.
struct OfferSection: View {
    let model: TodayModel
    let now: Date
    let onStart: (Offer) -> Void
    let onFinish: () -> Void
    let onShowHidden: () -> Void

    /// To scroll there. With large text, the menu that hides an idea is a whole screen below.
    static let undoRow = "undoRow"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let plan = model.plan(at: now) {
                PlanCard(
                    plan: plan, phase: plan.phase(at: now), onStart: { onStart(plan.offer) }, onFinish: onFinish,
                    onCancel: model.cancel)
            } else {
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

    private var ideas: some View {
        let ideas = model.ideas(at: now), open = model.openIdea(at: now)
        let onlyHiddenFit = ideas.isEmpty && model.hidesFittingIdeas(at: now)
        let hasRows = !ideas.isEmpty || onlyHiddenFit
        return VStack(alignment: .leading, spacing: 12) {
            Text(.ideasTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if !hasRows {
                Text(.ideasEmpty).foregroundStyle(Theme.secondaryText)
            }
            if hasRows || !model.justHidden.isEmpty {
                VStack(spacing: 0) {
                    if !model.justHidden.isEmpty {
                        // Above the ideas, because below them the tab bar can cover it.
                        UndoRow(.ideasHidden, identifier: "undoHide", action: undoHide)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            .id(Self.undoRow)
                        if hasRows { Divider().padding(.leading, 16) }
                    }
                    if onlyHiddenFit { HiddenIdeasRow(action: onShowHidden) }
                    ForEach(ideas) { idea in
                        IdeaRow(
                            idea: idea, isOpen: idea == open, onOpen: { model.open(idea.id) },
                            onStart: { onStart(.idea(idea.id)) }, onHide: { hide(idea.id) })
                        if idea != ideas.last { Divider().padding(.leading, 56) }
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

    private func hide(_ idea: IdeaID) {
        withAnimation(reduceMotion ? nil : .default) { model.hide(idea) }
        announce(.ideasHidden)
    }

    private func undoHide() {
        withAnimation(reduceMotion ? nil : .default) { model.undoHide() }
        announce(.ideasShownAgain)
    }
}

/// One thing to do. Only the open one shows its reason and its button, so there's one thing to decide at a time.
private struct IdeaRow: View {
    let idea: Idea
    let isOpen: Bool
    let onOpen: () -> Void
    let onStart: () -> Void
    let onHide: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var iconWidth = 28

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: idea.symbol)
                    .foregroundStyle(.tint)
                    .frame(width: iconWidth)
                    .accessibilityHidden(true)
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(idea.id.title).font(isOpen ? .headline : .body)
                        if isOpen {
                            Text(idea.id.reason)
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
                .accessibilityIdentifier("idea")
                if isOpen, !dynamicTypeSize.isAccessibilitySize {
                    // The dots line up with the edge of the button below, and don't push the title down.
                    more.padding(.trailing, -12).padding(.vertical, -10)
                }
            }
            if isOpen {
                PrimaryButton(.ideasStart, action: onStart)
                    .accessibilityIdentifier("start")
                    .padding(.bottom, 4)
                // Next to the title, it would take the room that large text needs.
                if dynamicTypeSize.isAccessibilitySize { more.frame(maxWidth: .infinity) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, isOpen ? 12 : 6)
    }

    /// Quiet and out of the way of the main button, and one tap more, so nobody hides an idea by accident.
    private var more: some View {
        Menu {
            Button(action: onHide) {
                Text(.ideasNotForMe)
                Text(.ideasNotForMeDetail)
                Image(systemName: "eye.slash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .foregroundStyle(Theme.secondaryText)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .accessibilityLabel(Text(.ideasMore))
        .accessibilityIdentifier("moreAboutIdea")
    }
}

/// Stands where the ideas would be if the user hadn't hidden all that fit. Says so, and leads to them.
private struct HiddenIdeasRow: View {
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        Button(action: action) {
            layout {
                Text(.ideasOnlyHidden)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(.ideasOnlyHiddenShow).fontWeight(.semibold).foregroundStyle(.tint)
            }
            .frame(minHeight: 44)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("showHidden")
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

private extension Energy {
    var title: LocalizedStringResource {
        switch self {
        case .low: .energyLow
        case .medium: .energyMedium
        case .high: .energyHigh
        }
    }
}
