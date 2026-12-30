import AufblickCore
import FamilyControls
import Foundation

/// The apps, categories and websites the user chose. Apple only hands out opaque tokens, so Aufblick
/// never learns which apps they are.
nonisolated enum ProtectedApps {
    private static let key = OnboardingStore.protectedAppsKey

    static func load() -> FamilyActivitySelection {
        guard let data = AppGroup.defaults.data(forKey: key),
              let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
        else { return FamilyActivitySelection() }
        return selection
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
