import AufblickCore
import Foundation
import ManagedSettings

/// Handles the two buttons on the shield. The main one opens Aufblick with its ideas. Where iOS can't do
/// that yet, it starts a session of the usual length right away, or goes on until the next reminder.
final class ShieldActionExtension: ShieldActionDelegate {
    override func handle(
        action: ShieldAction, for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        completionHandler(respond(to: action, on: .app(application)))
    }

    override func handle(
        action: ShieldAction, for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        completionHandler(respond(to: action, on: .website(webDomain)))
    }

    override func handle(
        action: ShieldAction, for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        completionHandler(respond(to: action, on: .category(category)))
    }

    /// The answer never depends on whether something could be saved.
    private func respond(to action: ShieldAction, on item: ReachedItem) -> ShieldActionResponse {
        let gatekeeper = Gatekeeper.live()
        guard action == .primaryButtonPressed else {
            // Whoever decides against it doesn't need to be reminded of it in Aufblick.
            gatekeeper.remember(nil)
            return .close
        }
        if #available(iOS 26.5, *) {
            gatekeeper.remember(item.reach(at: .now))
            return .openParentalControlsApp
        }

        do {
            switch gatekeeper.status(at: .now) {
            case .ready: try gatekeeper.startSession(minutes: gatekeeper.suggestedMinutes(at: .now), at: .now)
            case .reminder: try gatekeeper.goOn(at: .now)
            case .session, .emergency, .untilReminder, .pause, .limitReached: return .close
            }
            return .none
        } catch {
            return .close
        }
    }
}
