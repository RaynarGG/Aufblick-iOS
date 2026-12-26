import SwiftUI

/// A text button for everything that isn't the main thing to do. The whole row reacts to a tap, not just the text.
struct QuietButton: View {
    let title: LocalizedStringResource
    let symbol: String?
    let action: () -> Void

    init(_ title: LocalizedStringResource, symbol: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(title)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
        }
    }
}
