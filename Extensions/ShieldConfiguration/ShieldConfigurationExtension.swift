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
        let gatekeeper = Gatekeeper.live()
        switch gatekeeper.status(at: .now) {
        case .ready(let remaining):
            return day(
                title: .shieldReadyTitle,
                subtitle: .shieldReadySubtitle(minutes: minutesText(remaining)),
                primary: .shieldReadyOpen(minutes: minutesText(gatekeeper.suggestedMinutes(at: .now))))
        case .pause(let end):
            return night(
                title: .statusPauseTitle,
                subtitle: .shieldPauseSubtitle(time: end.formatted(date: .omitted, time: .shortened)))
        case .limitReached:
            return night(title: .statusLimitTitle, subtitle: .statusLimitDetail)
        case .session, .emergency:
            // Only visible for a moment, while iOS lifts the shield.
            return night(title: .shieldOpeningTitle, subtitle: .shieldOpeningSubtitle)
        }
    }

    private func day(
        title: LocalizedStringResource, subtitle: LocalizedStringResource, primary: LocalizedStringResource
    ) -> ShieldConfiguration {
        let ink = UIColor(red: 0.11, green: 0.14, blue: 0.22, alpha: 1)
        return ShieldConfiguration(
            backgroundColor: UIColor(red: 0.75, green: 0.88, blue: 0.95, alpha: 1),
            icon: UIImage(named: "ShieldAwake"),
            title: .init(text: String(localized: title), color: ink),
            subtitle: .init(text: String(localized: subtitle), color: ink),
            primaryButtonLabel: .init(text: String(localized: primary), color: ink),
            primaryButtonBackgroundColor: UIColor(red: 0.93, green: 0.60, blue: 0.33, alpha: 1),
            secondaryButtonLabel: .init(text: String(localized: .pickerCancel), color: ink))
    }

    private func night(title: LocalizedStringResource, subtitle: LocalizedStringResource) -> ShieldConfiguration {
        ShieldConfiguration(
            backgroundColor: UIColor(red: 0.11, green: 0.14, blue: 0.22, alpha: 1),
            icon: UIImage(named: "ShieldAsleep"),
            title: .init(text: String(localized: title), color: .white),
            subtitle: .init(text: String(localized: subtitle), color: .white),
            primaryButtonLabel: .init(text: String(localized: .shieldClose), color: .black),
            primaryButtonBackgroundColor: .white)
    }
}
