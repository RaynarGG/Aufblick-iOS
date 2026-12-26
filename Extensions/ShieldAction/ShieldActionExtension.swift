import AufblickCore
import Foundation
import ManagedSettings

/// Handles the two buttons on the shield. The main one opens Aufblick with its ideas. Where iOS can't do
/// that yet, it starts a session of the usual length right away.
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
        guard action == .primaryButtonPressed else { return .close }
        if #available(iOS 26.5, *) { return .openParentalControlsApp }

        let gatekeeper = Gatekeeper.live()
        guard case .ready = gatekeeper.status(at: .now) else { return .close }
        do {
            try gatekeeper.startSession(minutes: gatekeeper.suggestedMinutes(at: .now), at: .now)
            return .none
        } catch {
            return .close
        }
    }
}
