import SwiftUI

/// Brand colors. Contrast figures are WCAG ratios; body text needs 4.5:1.
/// Everything else uses system colors, so contrast settings and dark mode keep working.
enum Theme {
    /// Fill of the one primary action per screen. Its label must use `onBrand` (7.5:1); white is only 2.2:1.
    static let brand = Color(hex: 0xEE9A54)
    static let onBrand = Color(hex: 0x1F1D1B)
    /// The part of a primary button that hasn't filled yet. `onBrand` stays readable on it (11.3:1 and 5.5:1).
    static let brandUnfilled = Color(light: 0xF5CDA6, dark: 0xB98A5E)
    /// Supporting text. The system's secondary label only reaches 3.1:1 on our backgrounds, this one 5.2:1.
    static let secondaryText = Color(light: 0x5C5C63, dark: 0xAEAEB2)
}

/// Not bound to the main actor: during an animation, SwiftUI asks for colors on a thread of its own, and Swift stops the
/// app when a closure is called on the wrong one.
nonisolated extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }
}

#if DEBUG
extension Color {
    // Only for one build: how it was.
    init(oldLight light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }
}
#endif

/// The screen's single most important action.
struct PrimaryButton: View {
    let title: LocalizedStringResource
    let action: () -> Void

    init(_ title: LocalizedStringResource, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) { Text(title).primaryLabel() }
            .primaryButton()
    }
}

extension View {
    func primaryLabel() -> some View {
        font(.headline)
            .foregroundStyle(Theme.onBrand)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    func primaryButton() -> some View {
        buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(Theme.brand)
    }
}
