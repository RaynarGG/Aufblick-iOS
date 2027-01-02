import AufblickCore
import SwiftUI

nonisolated enum SettingsPage: Hashable {
    case method, interests, hiddenIdeas, stickers, howItWorks, helpAndPrivacy
}

/// What someone sets once and rarely touches again, and what they may want to look up.
struct SettingsView: View {
    let blocking: BlockingModel
    let today: TodayModel
    let now: Date
    /// Only counts once the settings close, so a slip is easily undone. What ends the day also needs a yes.
    @Binding var settings: BlockingSettings
    /// The page that is open, because Today leads straight to one of them.
    @Binding var path: [SettingsPage]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var wantsToChooseApps = false
    @State private var isAskingToEndDay = false

    private var lock: SettingsLock? { blocking.settingsLock(at: now) }
    private var endsToday: Bool { lock == nil && blocking.wouldBeSpent(with: settings, at: now) }

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                Section {
                    NavigationLink(value: SettingsPage.method) {
                        LabeledContent {
                            Text(settings.method.title).foregroundStyle(Theme.secondaryText)
                        } label: {
                            Text(.settingsMethod)
                        }
                    }
                    .accessibilityIdentifier("method")
                    Button(blocking.knowsAppsAreProtected ? .setupChangeApps : .setupChooseApps) { wantsToChooseApps = true }
                        // Without the permission it's also the way to give it back.
                        .disabled(blocking.isProtecting && !blocking.canChooseApps(at: now))
                        .accessibilityIdentifier("chooseAppsInSettings")
                } footer: {
                    Text(verbatim: note)
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityIdentifier("settingsNote")
                }
                Section {
                    NavigationLink(value: SettingsPage.interests) { Text(.interestsTitle) }
                    if !today.hidden.isEmpty {
                        NavigationLink(value: SettingsPage.hiddenIdeas) { Text(.ideasHiddenTitle) }
                    }
                    NavigationLink(value: SettingsPage.stickers) { Text(.stickersTitle) }
                }
                Section {
                    NavigationLink(value: SettingsPage.howItWorks) { Text(.howTitle) }
                    NavigationLink(value: SettingsPage.helpAndPrivacy) { Text(.helpAndPrivacyTitle) }
                }
            }
            .navigationDestination(for: SettingsPage.self) { page in
                switch page {
                case .method: MethodPage(blocking: blocking, now: now, settings: $settings)
                case .interests: InterestsPage(model: today)
                case .hiddenIdeas:
                    // Today leads straight here, and the way back shouldn't lead through settings that nobody opened.
                    HiddenIdeasPage(model: today).toolbar { done }
                case .stickers:
                    // On the way to WhatsApp, the settings close, and only then a new method counts.
                    StickersPage(way: WayToWhatsApp(
                        status: blocking.status(with: settings, at: now), isProtecting: blocking.isProtecting))
                case .howItWorks: InfoPage.howItWorks(settings)
                case .helpAndPrivacy: InfoPage.helpAndPrivacy
                }
            }
            .navigationTitle(Text(.settingsTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { done }
        }
        .appChooser(isRequested: $wantsToChooseApps, blocking: blocking)
        // Swiping down would skip the question.
        .interactiveDismissDisabled(endsToday)
        .alert(Text(.settingsEndDayTitle), isPresented: $isAskingToEndDay) {
            Button(.settingsEndDayAction, role: .destructive) {
                blocking.change(to: settings, confirmed: true)
                dismiss()
            }
            Button(.settingsEndDayCancel, role: .cancel) {}
        } message: {
            Text(.settingsEndDayMessage(
                used: minutesText(blocking.usedMinutes(at: now)), budget: minutesText(settings.dailyBudgetMinutes)))
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { isAskingToEndDay = false }
        }
    }

    private var done: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button(.settingsDone) {
                if endsToday { isAskingToEndDay = true } else { dismiss() }
            }
        }
    }

    private var note: String {
        // What ends the day comes first, because that can't be taken back.
        if endsToday { return String(localized: blocking.endsTodayNote(at: now)) }
        if blocking.protection.lostPermission { return doubtsNote(.setupLost) }
        if let chooseAgain = blocking.protection.chooseAgainNote { return doubtsNote(chooseAgain) }
        if let lock { return lock.note(isSure: true) }
        return switch settings.method {
        case .chooseTime: String(localized: .settingsNoteBudget(minutes: minutesText(settings.dailyBudgetMinutes)))
        case .reminders: String(localized: .reminderNote(minutes: minutesText(settings.reminderMinutes)))
        }
    }

    private func doubtsNote(_ doubts: LocalizedStringResource) -> String {
        let doubts = String(localized: doubts)
        return lock.map { doubts + " " + $0.note(isSure: false) } ?? doubts
    }
}

#if DEBUG
#Preview("Ready") {
    @Previewable @State var settings = BlockingSettings()
    @Previewable @State var path: [SettingsPage] = []
    SettingsView(
        blocking: DebugScene.ready.makeBlocking(), today: DebugScene.makeToday(), now: .now, settings: $settings,
        path: $path)
}
#Preview("Break") {
    @Previewable @State var settings = BlockingSettings()
    @Previewable @State var path: [SettingsPage] = []
    SettingsView(
        blocking: DebugScene.pause.makeBlocking(), today: DebugScene.makeToday(), now: .now, settings: $settings,
        path: $path)
}
#endif
