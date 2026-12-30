import AufblickCore
import FamilyControls
import Foundation

/// The apps, categories and websites the user chose. Apple only hands out opaque tokens, so Aufblick
/// never learns which apps they are.
nonisolated enum ProtectedApps {
    private static let key = OnboardingStore.protectedAppsKey

    /// `nil` if nothing is stored or it can't be read. A list that someone has emptied is stored, too.
    static func stored() -> FamilyActivitySelection? {
        AppGroup.defaults.data(forKey: key).flatMap {
            try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0)
        }
    }

    static func save(_ selection: FamilyActivitySelection) {
        guard let data = try? JSONEncoder().encode(selection) else { return }
        AppGroup.defaults.set(data, forKey: key)
    }
}

extension FamilyActivitySelection {
    nonisolated var count: Int {
        applicationTokens.count + categoryTokens.count + webDomainTokens.count
    }

    nonisolated func adding(_ other: FamilyActivitySelection) -> FamilyActivitySelection {
        var all = self
        all.applicationTokens.formUnion(other.applicationTokens)
        all.categoryTokens.formUnion(other.categoryTokens)
        all.webDomainTokens.formUnion(other.webDomainTokens)
        return all
    }
}
