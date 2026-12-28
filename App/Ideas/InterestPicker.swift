import AufblickCore
import SwiftUI

/// The rows to choose interests from, for any list or form.
struct InterestPicker: View {
    let chosen: Set<Interest>
    let onToggle: (Interest) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ForEach(Interest.allCases, id: \.self) { interest in
            let isChosen = chosen.contains(interest)
            Button { onToggle(interest) } label: {
                HStack {
                    title(of: interest).frame(maxWidth: .infinity, alignment: .leading)
                    // Always there, so that no text moves.
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(.tint)
                        .opacity(isChosen ? 1 : 0)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .accessibilityAddTraits(isChosen ? .isSelected : [])
        }
    }

    @ViewBuilder
    private func title(of interest: Interest) -> some View {
        let text = Text(interest.title).foregroundStyle(Color.primary)
        if dynamicTypeSize.isAccessibilitySize {
            text // The icon is just decoration, and here the text needs the room.
        } else {
            Label { text } icon: {
                Image(systemName: interest.symbol).foregroundStyle(.tint).accessibilityHidden(true)
            }
        }
    }
}

private extension Interest {
    var title: LocalizedStringResource {
        switch self {
        case .sport: .interestSport
        case .music: .interestMusic
        case .reading: .interestReading
        case .nature: .interestNature
        case .technology: .interestTechnology
        case .cooking: .interestCooking
        case .art: .interestArt
        case .social: .interestSocial
        case .household: .interestHousehold
        }
    }

    var symbol: String {
        switch self {
        case .sport: "figure.run"
        case .music: "music.note"
        case .reading: "book"
        case .nature: "leaf"
        case .technology: "laptopcomputer"
        case .cooking: "fork.knife"
        case .art: "paintpalette"
        case .social: "person.2"
        case .household: "house"
        }
    }
}

#Preview {
    @Previewable @State var chosen: Set<Interest> = [.music, .cooking]
    Form { InterestPicker(chosen: chosen) { chosen.formSymmetricDifference([$0]) } }
}
