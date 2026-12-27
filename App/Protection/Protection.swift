import AufblickCore
import FamilyControls
import Foundation
import Observation

/// Permission for Screen Time and the choice of protected apps.
@Observable
final class Protection {
    /// What is saved. Apple's picker works on a copy, because the gatekeeper decides what counts in the end.
    private(set) var selection: FamilyActivitySelection
    private(set) var isAuthorized: Bool
    private let save: (FamilyActivitySelection) -> Void
    private let hasPermission: () -> Bool
    private let requestPermission: () async throws -> Void

    init(
        selection: FamilyActivitySelection, save: @escaping (FamilyActivitySelection) -> Void,
        hasPermission: @escaping () -> Bool, requestPermission: @escaping () async throws -> Void
    ) {
        self.selection = selection
        self.save = save
        self.hasPermission = hasPermission
        self.requestPermission = requestPermission
        isAuthorized = hasPermission()
    }

    /// Asks for permission the first time. iOS shows its own dialog.
    func authorize() async throws {
        try await requestPermission()
        // Not read back, because nobody promises that iOS already reports it at this moment.
        isAuthorized = true
    }

    /// The user can withdraw the permission in Settings at any time.
    func refresh() {
        isAuthorized = hasPermission()
    }

    func choose(_ chosen: FamilyActivitySelection, through gatekeeper: Gatekeeper) {
        selection = gatekeeper.changeProtectedApps(
            from: selection, to: chosen, at: .now, adding: { $0.adding($1) }, save: save)
    }

    static func live() -> Protection {
        Protection(
            selection: ProtectedApps.load(), save: ProtectedApps.save,
            hasPermission: { AuthorizationCenter.shared.authorizationStatus == .approved },
            requestPermission: { try await AuthorizationCenter.shared.requestAuthorization(for: .individual) })
    }
}
