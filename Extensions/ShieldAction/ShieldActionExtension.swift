import AufblickCore
import Foundation
import ManagedSettings

/// Handles the two buttons on the shield. iOS can't open Aufblick from here, so the main button
/// starts a session of the last chosen length right away.
final class ShieldActionExtension: ShieldActionDelegate {
    override func handle(
        action: ShieldAction, for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        completionHandler(respond(to: action))
    }

    override func handle(
        action: ShieldAction, for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        completionHandler(respond(to: action))
    }

    override func handle(
        action: ShieldAction, for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        completionHandler(respond(to: action))
    }

    private func respond(to action: ShieldAction) -> ShieldActionResponse {
        let gatekeeper = Gatekeeper.live()
        guard action == .primaryButtonPressed, case .ready = gatekeeper.status(at: .now) else { return .close }
        do {
            try gatekeeper.startSession(minutes: gatekeeper.suggestedMinutes(at: .now), at: .now)
            return .none
        } catch {
            return .close
        }
    }
}
