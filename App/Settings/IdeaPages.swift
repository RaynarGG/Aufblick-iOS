import AufblickCore
import SwiftUI

/// Which ideas come first. Counts at once and at any time, because no app opens sooner for it.
struct InterestsPage: View {
    let model: TodayModel

    var body: some View {
        Form {
            Section {
                InterestPicker(chosen: model.interests, onToggle: model.toggle)
            } footer: {
                Text(.interestsNote).foregroundStyle(Theme.secondaryText)
            }
        }
        .navigationTitle(Text(.interestsTitle))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Everything that was "Not for Me", the latest first, and the way back.
struct HiddenIdeasPage: View {
    let model: TodayModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Form {
            Section {
                ForEach(model.hidden.reversed(), id: \.self, content: row)
                if model.hidden.isEmpty {
                    // Stays open after the last one came back, instead of throwing someone out.
                    Text(.ideasHiddenNone).foregroundStyle(Theme.secondaryText)
                }
            } footer: {
                Text(.ideasHiddenNote).foregroundStyle(Theme.secondaryText)
            }
        }
        .animation(reduceMotion ? nil : .default, value: model.hidden)
        .navigationTitle(Text(.ideasHiddenTitle))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ idea: IdeaID) -> some View {
        let title = String(localized: idea.title)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true) // The button says it already.
            Button {
                model.showAgain(idea)
                announce(.ideasShownAgain)
            } label: {
                Text(.ideasShowAgain)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(.ideasShowAgainSpoken(idea: title)))
        }
    }
}

#if DEBUG
#Preview("Interests") { NavigationStack { InterestsPage(model: DebugScene.makeToday()) } }
#Preview("Hidden") { NavigationStack { HiddenIdeasPage(model: DebugScene.makeToday()) } }
#endif
