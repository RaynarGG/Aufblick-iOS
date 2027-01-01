import AufblickCore
import Combine
import FamilyControls
import Foundation
import Observation

/// Permission for Screen Time and the choice of protected apps.
@Observable
final class Protection {
    /// What is saved. Apple's picker works on a copy, because the gatekeeper decides what counts in the end.
    private(set) var selection: FamilyActivitySelection
    private(set) var isAuthorized: Bool
    private(set) var doubts: PermissionDoubts
    /// iOS may report a change at any time, for example shortly after the start.
    let permissionChanges: AnyPublisher<Void, Never>
    private let stored: () -> FamilyActivitySelection?
    private let save: (FamilyActivitySelection) -> Void
    private let permission: () -> PermissionDoubts.Permission
    private let doubtsStore: PermissionDoubtsStore
    private let requestPermission: () async throws -> Void

    /// - Parameter stored: What the app group holds, or `nil` if that can't be read.
    init(
        stored: @escaping () -> FamilyActivitySelection?, save: @escaping (FamilyActivitySelection) -> Void,
        permission: @escaping () -> PermissionDoubts.Permission, permissionChanges: AnyPublisher<Void, Never>,
        doubtsStore: PermissionDoubtsStore, requestPermission: @escaping () async throws -> Void
    ) {
        self.stored = stored
        selection = stored() ?? FamilyActivitySelection()
        self.save = save
        self.permission = permission
        self.permissionChanges = permissionChanges
        self.doubtsStore = doubtsStore
        self.requestPermission = requestPermission
        isAuthorized = permission() == .given
        doubts = doubtsStore.load()
    }

    /// Asks for permission the first time. iOS shows its own dialog.
    func authorize() async throws {
        // Remembered before asking, because Aufblick may already read the new answer while the dialog closes.
        let wasLost = lostPermission
        try await requestPermission()
        if wasLost { changeDoubts { $0.permissionIsBack(hasApps: true) } }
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
        let permission = permission()
        isAuthorized = permission == .given
        // What can't be read doesn't replace what is known.
        if let stored = stored(), stored != selection { selection = stored }
        changeDoubts {
            $0.include(doubtsStore.load())
            $0.read(permission, hasApps: selection.count > 0)
        }
    }

    /// Someone leaves Aufblick, maybe for the iOS Settings.
    func leave() { changeDoubts { $0.leave() } }

    /// Someone has seen in Apple's picker which apps are chosen, whether they changed anything or not.
    func choiceIsChecked() { changeDoubts { $0.choiceIsChecked() } }

    private func changeDoubts(_ change: (inout PermissionDoubts) -> Void) {
        var next = doubts
        change(&next)
        guard next != doubts else { return }
        doubts = next
        doubtsStore.save(next)
    }

    /// Why Aufblick doesn't claim that the apps are protected, but asks for them once more. `nil` if there's nothing to doubt.
    var chooseAgainNote: LocalizedStringResource? {
        // A version that didn't count yet may have stored more than iOS closes.
        if !selection.fits { return .setupTooManyStored(limit: shieldLimit.formatted()) }
        return doubts.shouldChooseAgain ? .setupChooseAgain : nil
    }

    var shouldChooseAgain: Bool { chooseAgainNote != nil }

    func choose(_ chosen: FamilyActivitySelection, through gatekeeper: Gatekeeper) throws(TooManyApps) {
        selection = try gatekeeper.changeProtectedApps(from: selection, to: chosen, at: .now, save: save)
    }

    static func live() -> Protection {
        Protection(
            stored: ProtectedApps.stored, save: ProtectedApps.save,
            permission: {
                switch AuthorizationCenter.shared.authorizationStatus {
                case .approved: .given
                case .denied: .withdrawn
                default: .missing
                }
            },
            // It announces a change before it has happened, on a thread nobody promises. A moment later, on the main one,
            // whoever asks gets the new answer. These closures must not belong to the main actor, or the app stops there.
            permissionChanges: AuthorizationCenter.shared.$authorizationStatus
                .map { @Sendable _ in }
                .debounce(for: .seconds(0.5), scheduler: DispatchQueue.main)
                .eraseToAnyPublisher(),
            doubtsStore: PermissionDoubtsStore(defaults: AppGroup.defaults),
            requestPermission: { try await AuthorizationCenter.shared.requestAuthorization(for: .individual) })
    }
}
