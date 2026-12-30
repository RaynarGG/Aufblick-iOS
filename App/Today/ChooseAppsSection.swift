import AufblickCore
import SwiftUI

/// Stands in for the way into the apps while none are protected. Today works without them, so it only offers it.
struct ChooseAppsSection: View {
    let protection: Protection
    let onChoose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(.appsTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(protection.lostPermission ? .setupLost : .setupNone)
                    if !protection.lostPermission, !protection.isAuthorized { Text(.setupPermission) }
                }
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                SecondaryButton(.setupChooseApps, action: onChoose)
                    .accessibilityIdentifier("chooseApps")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
    }
}
