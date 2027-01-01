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
        let gatekeeper = Gatekeeper.live(), today = TodayStore.live().load()
        let offer = offer(in: today, at: now), moreIdeas = moreIdeas(in: today, at: now)
        switch gatekeeper.statusForShield(at: now) {
        case .ready:
            let minutes = gatekeeper.suggestedMinutes(at: now)
            return awake(
                minutes: minutes, whatFollows: whatFollows(minutes, in: gatekeeper.state, at: now), offer: offer,
                moreIdeas: moreIdeas)
        case .reminder:
            let minutes = gatekeeper.state.reminderMinutes
            return awake(
                minutes: minutes, whatFollows: String(localized: .reminderNote(minutes: minutesText(minutes))), offer: offer,
                moreIdeas: moreIdeas)
        case .pause(let end):
            let time = end.formatted(date: .omitted, time: .shortened)
            return night(title: .statusPauseTitle, subtitle: lines(String(localized: .shieldPauseSubtitle(time: time)), offer, moreIdeas))
        case .limitReached:
            return night(title: .statusLimitTitle, subtitle: lines(String(localized: .statusLimitDetail), offer, moreIdeas))
        case .session, .emergency, .untilReminder:
            // Only visible for a moment, while iOS lifts the shield.
            return night(title: .shieldOpeningTitle, subtitle: String(localized: .shieldOpeningSubtitle))
        }
    }

    private func awake(minutes: Int, whatFollows: String, offer: String, moreIdeas: String?) -> ShieldConfiguration {
        shield(
            icon: "ShieldAwake", title: .statusReadyTitle,
            // Where the button opens the apps, say what follows.
            subtitle: lines(offer, ShieldButton.opensAufblick ? nil : whatFollows, moreIdeas),
            primary: ShieldButton.opensAufblick ? .shieldOpenAufblick : .shieldReadyOpen(minutes: minutesText(minutes)),
            secondary: .pickerCancel)
    }

    private func whatFollows(_ minutes: Int, in state: BlockingState, at now: Date) -> String {
        let after = SessionRules.statusAfterSession(minutes: minutes, in: state, at: now, calendar: .autoupdatingCurrent)
        if case .limitReached = after { return String(localized: .sessionEndsDay) }
        return String(localized: .shieldBreakNote)
    }

    /// What the user set out to do, or else the to-do, habit or idea that Aufblick opens with.
    private func offer(in today: TodayState, at now: Date) -> String {
        guard let offer = today.offerOnShield(at: now, calendar: .autoupdatingCurrent) else { return "" }
        let title = short(offer.title)
        if today.plan(at: now) != nil { return String(localized: .shieldPlan(idea: title)) }
        return switch offer {
        case .toDo: String(localized: .shieldToDo(toDo: title))
        case .habit: String(localized: .shieldHabit(habit: title))
        case .idea: String(localized: .shieldIdea(idea: title))
        }
    }

    /// The shield is one screen that can't scroll, and a to-do or a habit can be as long as the user likes.
    private func short(_ text: String) -> String {
        text.count > 80 ? "\(text.prefix(79))…" : text
    }

    /// Points to Aufblick where the button can't open it, but only if there's more to find.
    private func moreIdeas(in today: TodayState, at now: Date) -> String? {
        guard !ShieldButton.opensAufblick, today.hasIdeasBeyondFirst(at: now, calendar: .autoupdatingCurrent) else { return nil }
        return String(localized: .shieldMoreIdeas)
    }

    private func lines(_ parts: String?...) -> String {
        parts.compactMap(\.self).filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    private func night(title: LocalizedStringResource, subtitle: String) -> ShieldConfiguration {
        shield(
            icon: "ShieldAsleep", title: title, subtitle: subtitle,
            primary: ShieldButton.opensAufblick ? .shieldOpenAufblick : .shieldClose,
            secondary: ShieldButton.opensAufblick ? .shieldClose : nil)
    }

    /// iOS lays a light or dark material over the background, so only a hint of its color is left, and draws
    /// the main button's label white. `label` is the one text color that reads well on both.
    private func shield(
        icon: String, title: LocalizedStringResource, subtitle: String,
        primary: LocalizedStringResource, secondary: LocalizedStringResource?
    ) -> ShieldConfiguration {
        ShieldConfiguration(
            backgroundColor: UIColor(red: 0.25, green: 0.50, blue: 0.95, alpha: 1),
            icon: UIImage(named: icon),
            title: .init(text: String(localized: title), color: .label),
            subtitle: .init(text: subtitle, color: .label),
            primaryButtonLabel: .init(text: String(localized: primary), color: .white),
            // The accent color for light mode, 0xA4530F: 5.5:1 with white.
            primaryButtonBackgroundColor: UIColor(red: 0.643, green: 0.325, blue: 0.059, alpha: 1),
            secondaryButtonLabel: secondary.map {
                ShieldConfiguration.Label(text: String(localized: $0), color: .label)
            })
    }
}
