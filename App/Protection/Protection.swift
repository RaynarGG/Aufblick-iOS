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
    /// Someone took the permission back and gave it again. According to Apple, the tokens chosen before are void then, and
    /// nothing tells whether that's true. So Aufblick asks for the apps once more instead of claiming that they're protected.
    private(set) var shouldChooseAgain = false
    private let stored: () -> FamilyActivitySelection?
    private let save: (FamilyActivitySelection) -> Void
    private let hasPermission: () -> Bool
    private let isWithdrawn: () -> Bool
    private let doubts: UserDefaults
    private let requestPermission: () async throws -> Void

    private static let doubtsKey = "protectedAppsShouldBeChosenAgain"

    /// - Parameters:
    ///   - stored: What the app group holds, or `nil` if that can't be read.
    ///   - isWithdrawn: Whether iOS says so outright. Without that, the permission may just not be known yet.
    ///   - doubts: Where it remembers that the apps should be chosen again.
    init(
        stored: @escaping () -> FamilyActivitySelection?, save: @escaping (FamilyActivitySelection) -> Void,
        hasPermission: @escaping () -> Bool, isWithdrawn: @escaping () -> Bool, doubts: UserDefaults,
        requestPermission: @escaping () async throws -> Void
    ) {
        self.stored = stored
        selection = stored() ?? FamilyActivitySelection()
        self.save = save
        self.hasPermission = hasPermission
        self.isWithdrawn = isWithdrawn
        self.doubts = doubts
        self.requestPermission = requestPermission
        isAuthorized = hasPermission()
        shouldChooseAgain = doubts.bool(forKey: Self.doubtsKey)
    }

    /// Asks for permission the first time. iOS shows its own dialog.
    func authorize() async throws {
        try await requestPermission()
        if lostPermission { setShouldChooseAgain(true) }
        // Not read back, because nobody promises that iOS already reports it at this moment.
        isAuthorized = true
    }

    /// Someone chose apps, but took the permission back.
    var lostPermission: Bool { !isAuthorized && selection.count > 0 }

    /// The user can withdraw the permission in Settings at any time. And if iOS started the app before the first unlock after
    /// a restart, the stored choice couldn't be read yet.
    ///
    /// Never gets in the way of a choice: Apple's picker works on a copy, and `choose` saves before anyone can call this.
    func refresh() {
        isAuthorized = hasPermission()
        // What can't be read doesn't replace what is known.
        if let stored = stored(), stored != selection { selection = stored }
        shouldChooseAgain = doubts.bool(forKey: Self.doubtsKey)
        if isWithdrawn(), selection.count > 0 { setShouldChooseAgain(true) }
    }

    /// Someone has seen in Apple's picker which apps are chosen, whether they changed anything or not.
    func choiceIsChecked() {
        if shouldChooseAgain { setShouldChooseAgain(false) }
    }

    private func setShouldChooseAgain(_ value: Bool) {
        shouldChooseAgain = value
        doubts.set(value, forKey: Self.doubtsKey)
    }

    func choose(_ chosen: FamilyActivitySelection, through gatekeeper: Gatekeeper) {
        selection = gatekeeper.changeProtectedApps(
            from: selection, to: chosen, at: .now, adding: { $0.adding($1) }, save: save)
    }

    static func live() -> Protection {
        Protection(
            stored: ProtectedApps.stored, save: ProtectedApps.save,
            hasPermission: { AuthorizationCenter.shared.authorizationStatus == .approved },
            isWithdrawn: { AuthorizationCenter.shared.authorizationStatus == .denied }, doubts: AppGroup.defaults,
            requestPermission: { try await AuthorizationCenter.shared.requestAuthorization(for: .individual) })
    }
}
