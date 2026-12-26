import SwiftUI

/// Brand colors. Contrast figures are WCAG ratios; body text needs 4.5:1.
/// Everything else uses system colors, so contrast settings and dark mode keep working.
enum Theme {
    /// Fill of the one primary action per screen. Its label must use `onBrand` (7.5:1); white is only 2.2:1.
    static let brand = Color(hex: 0xEE9A54)
    static let onBrand = Color(hex: 0x1F1D1B)
}

extension Color {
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

/// The screen's single most important action.
struct PrimaryButton: View {
    let title: LocalizedStringResource
    let action: () -> Void

    init(_ title: LocalizedStringResource, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.onBrand)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(Theme.brand)
    }
}

/// "10 min" in the user's language.
func minutesText(_ minutes: Int) -> String {
    Duration.seconds(minutes * 60).formatted(.units(allowed: [.minutes], width: .abbreviated))
}
