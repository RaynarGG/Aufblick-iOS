import SwiftUI

extension View {
    /// Looks like the rows of a list, on pages that are none.
    func card() -> some View {
        padding(.horizontal, 16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }
}
