import AufblickCore
import FamilyControls
import Foundation
import Observation

/// Permission for Screen Time and the choice of protected apps.
@Observable
final class Protection {
    var selection: FamilyActivitySelection {
        didSet { save(selection) }
    }
    private(set) var isAuthorized: Bool
    private let save: (FamilyActivitySelection) -> Void

    init(selection: FamilyActivitySelection, isAuthorized: Bool, save: @escaping (FamilyActivitySelection) -> Void) {
        self.selection = selection
        self.isAuthorized = isAuthorized
        self.save = save
    }

    /// Asks for permission the first time. iOS shows its own dialog.
    func authorize() async throws {
        try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        refresh()
    }

    /// The user can withdraw the permission in Settings at any time.
    func refresh() {
        isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
    }

    static func live() -> Protection {
        Protection(
            selection: ProtectedApps.load(),
            isAuthorized: AuthorizationCenter.shared.authorizationStatus == .approved,
            save: { selection in
                ProtectedApps.save(selection)
                Gatekeeper.live().protectedAppsChanged()
            })
    }
}
