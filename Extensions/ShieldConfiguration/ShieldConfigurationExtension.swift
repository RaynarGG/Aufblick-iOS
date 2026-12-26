import AufblickCore
import Foundation
import ManagedSettings
import ManagedSettingsUI
import UIKit

/// The screen iOS shows in place of a protected app.
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration { current }

    override func configuration(
        shielding application: Application, in category: ActivityCategory
    ) -> ShieldConfiguration { current }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { current }

    override func configuration(
        shielding webDomain: WebDomain, in category: ActivityCategory
    ) -> ShieldConfiguration { current }

    private var current: ShieldConfiguration {
        let now = Date.now
        let gatekeeper = Gatekeeper.live()
        switch gatekeeper.status(at: now) {
        case .ready:
            let minutes = minutesText(gatekeeper.suggestedMinutes(at: now))
            return day(
                title: .statusReadyTitle,
                // Where the button starts a session, say what follows.
                subtitle: lines(idea(at: now), ShieldButton.opensAufblick ? nil : String(localized: .shieldBreakNote), moreIdeas),
                primary: ShieldButton.opensAufblick ? .shieldOpenAufblick : .shieldReadyOpen(minutes: minutes))
        case .pause(let end):
            let time = end.formatted(date: .omitted, time: .shortened)
            return night(title: .statusPauseTitle, subtitle: lines(String(localized: .shieldPauseSubtitle(time: time)), idea(at: now), moreIdeas))
        case .limitReached:
            return night(title: .statusLimitTitle, subtitle: lines(String(localized: .statusLimitDetail), idea(at: now), moreIdeas))
        case .session, .emergency:
            // Only visible for a moment, while iOS lifts the shield.
            return night(title: .shieldOpeningTitle, subtitle: String(localized: .shieldOpeningSubtitle))
        }
    }

    /// What the user set out to do, or else the idea that Aufblick opens with.
    private func idea(at now: Date) -> String {
        let today = TodayStore.live().load()
        if let plan = today.plan(at: now) {
            return String(localized: .shieldPlan(idea: String(localized: plan.idea.title)))
        }
        guard let idea = today.ideas(at: now, calendar: .autoupdatingCurrent).first else { return "" }
        return String(localized: .shieldIdea(idea: String(localized: idea.id.title)))
    }

    /// Points to Aufblick where the button can't open it.
    private var moreIdeas: String? {
        ShieldButton.opensAufblick ? nil : String(localized: .shieldMoreIdeas)
    }

    private func lines(_ parts: String?...) -> String {
        parts.compactMap(\.self).filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    private func day(
        title: LocalizedStringResource, subtitle: String, primary: LocalizedStringResource
    ) -> ShieldConfiguration {
        let ink = UIColor(red: 0.11, green: 0.14, blue: 0.22, alpha: 1)
        return ShieldConfiguration(
            backgroundColor: UIColor(red: 0.75, green: 0.88, blue: 0.95, alpha: 1),
            icon: UIImage(named: "ShieldAwake"),
            title: .init(text: String(localized: title), color: ink),
            subtitle: .init(text: subtitle, color: ink),
            primaryButtonLabel: .init(text: String(localized: primary), color: ink),
            primaryButtonBackgroundColor: UIColor(red: 0.93, green: 0.60, blue: 0.33, alpha: 1),
            secondaryButtonLabel: .init(text: String(localized: .pickerCancel), color: ink))
    }

    private func night(title: LocalizedStringResource, subtitle: String) -> ShieldConfiguration {
        ShieldConfiguration(
            backgroundColor: UIColor(red: 0.11, green: 0.14, blue: 0.22, alpha: 1),
            icon: UIImage(named: "ShieldAsleep"),
            title: .init(text: String(localized: title), color: .white),
            subtitle: .init(text: subtitle, color: .white),
            primaryButtonLabel: .init(
                text: String(localized: ShieldButton.opensAufblick ? .shieldOpenAufblick : .shieldClose), color: .black),
            primaryButtonBackgroundColor: .white,
            secondaryButtonLabel: ShieldButton.opensAufblick
                ? ShieldConfiguration.Label(text: String(localized: .shieldClose), color: .white) : nil)
    }
}
