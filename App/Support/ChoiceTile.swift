import SwiftUI

/// One of a few options to pick from. The selection shows as border and checkmark, never by color alone.
struct ChoiceTile: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(isSelected ? .semibold : .regular))
                .multilineTextAlignment(.center)
                .padding(.vertical, 12)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Color(.secondarySystemGroupedBackground), in: shape)
                .overlay {
                    if isSelected { shape.strokeBorder(.tint, lineWidth: 2) }
                }
                .overlay(alignment: .topTrailing) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(.tint)
                            .padding(6)
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 16) }
}
