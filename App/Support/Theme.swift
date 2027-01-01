import SwiftUI

/// Brand colors. Contrast figures are WCAG ratios; body text needs 4.5:1.
/// Everything else uses system colors, so contrast settings and dark mode keep working.
enum Theme {
    /// Fill of the one primary action per screen. Its label must use `onBrand` (7.5:1); white is only 2.2:1.
    static let brand = Color(hex: 0xEE9A54)
    static let onBrand = Color(hex: 0x1F1D1B)
    /// A primary button that doesn't work yet. iOS would draw its text too pale: this one has 5.2:1 and 6:1.
    static let waiting = Color(light: 0xD8D8DD, dark: 0x48484A)
    static let onWaiting = Color(light: 0x55555C, dark: 0xD1D1D6)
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
        // `@Sendable` lets the compiler refuse everything in here that needs the main actor.
        self.init(uiColor: UIColor { @Sendable traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }
}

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
    func primaryLabel(_ color: Color = Theme.onBrand) -> some View {
        font(.headline)
            .foregroundStyle(color)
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
