import AufblickCore
import SwiftUI

/// The home screen, and what the shield opens when someone reaches for a protected app: Waddle, the user's first
/// to-do, a habit and a few things that would feel good right now, and only then the way into the apps. The lists have their own
/// tabs.
struct TodayView: View {
    let blocking: BlockingModel
    let today: TodayModel
    let status: BlockingStatus
    let now: Date
    /// Leads to the list, ready to write.
    let onWriteToDo: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var wantsToChooseApps = false
    @State private var isShowingSettings = false
    @State private var settingsPath: [SettingsPage] = []
    /// What the settings show. It becomes the real one when they close.
    @State private var settings = BlockingSettings()
    /// The question on the way into the apps: how long, whether to go on, or whether to use the emergency pass. Each
    /// time it opens, a new moment to think begins.
    @State private var wait: Wait?
    /// Tells apart who closes the question. Only "Not Now" and swiping it down are a decision against the apps.
    @State private var questionClosesInCode = false
    /// Screen Time didn't open the apps. The question says so and stays.
    @State private var startFailed = false
    @State private var scroll = ScrollPosition(edge: .top)
    @State private var clockHeight: CGFloat = 0
    @State private var clockAndBarHeight: CGFloat = 0
    @State private var heroHeight = CGFloat.infinity

    /// Without protected apps, no session, break or budget matters.
    private var shownStatus: BlockingStatus {
        blocking.isProtecting ? status : .ready(remainingMinutes: blocking.state.dailyBudgetMinutes)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { rows in
                content.onChange(of: today.justHidden) { showUndo(in: rows, $0, $1) }
            }
        }
            // Out here it's only the clock's area, without the navigation bar.
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { clockHeight = $0 }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .background else { return }
                // Whoever comes back from the shield should land on the first row, not in an old dialog.
                closeQuestion()
                isShowingSettings = false
                scroll.scrollTo(edge: .top)
            }
            .appChooser(isRequested: $wantsToChooseApps, blocking: blocking)
            .sheet(isPresented: $isShowingSettings) {
                SettingsView(blocking: blocking, today: today, now: now, settings: $settings, path: $settingsPath)
                    // An open sheet would stay dark when the break ends.
                    .preferredColorScheme(colorScheme)
            }
            .onChange(of: isShowingSettings) { _, isOpen in
                // However they were closed, also by leaving the app. Settings that end the day are dropped here: they
                // only count with the yes that the settings ask for.
                if !isOpen { withAnimation(reduceMotion ? nil : .default) { blocking.change(to: settings) } }
            }
            .sheet(item: $wait) { wait in
                question(wait)
                    .alert(Text(.focusStartFailedTitle), isPresented: $startFailed) {
                    } message: {
                        Text(.focusStartFailedMessage)
                    }
            }
            .onChange(of: wait) { old, new in
                if new != nil {
                    questionClosesInCode = false
                } else if let old, old.way != .emergencyPass, !questionClosesInCode {
                    withAnimation(reduceMotion ? nil : .default) { blocking.decideAgainstApps() }
                }
            }
            .onChange(of: status) {
                // The break may end behind the question about the pass, for example.
                if let wait, !blocking.isOpen(wait.way, at: now) { closeQuestion() }
            }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 24) {
                HorizonHero(
                    status: shownStatus, state: blocking.state,
                    finished: today.justFinished, streak: today.celebratedStreak(at: now),
                    isBusy: today.plan(at: now)?.phase(at: now) == .underWay,
                    barHeight: max(0, clockAndBarHeight - clockHeight))
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heroHeight = $0 }
                Group {
                    // Whoever took the permission back should notice before the ideas that nothing is protected.
                    let lostPermission = blocking.protection.lostPermission
                    if lostPermission { chooseApps }
                    OfferSection(
                        model: today, now: now,
                        onStart: start,
                        onFinish: { celebrate(today.finish) },
                        onCheck: { offer in celebrate { today.checkOff(offer) } },
                        onShowHidden: { showSettings([.hiddenIdeas]) })
                    if blocking.isProtecting {
                        AppsSection(
                            blocking: blocking, status: status, now: now,
                            onStart: { wait = blocking.setOut(for: $0) },
                            onChooseAgain: { wantsToChooseApps = true })
                    } else if !lostPermission {
                        chooseApps
                    }
                }
                .padding(.horizontal)
            }
            .padding(.bottom, 24)
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { clockAndBarHeight = $0 }
        .scrollPosition($scroll)
        .scrollBounceBehavior(.basedOnSize)
        .modifier(ClearClock(
            status: shownStatus, skyHeight: heroHeight, clockHeight: clockHeight,
            clockAndBarHeight: clockAndBarHeight))
        .background(Color(.systemGroupedBackground))
        // Without a title, because Waddle's line is one.
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings() } label: {
                    Label { Text(.settingsTitle) } icon: { Image(systemName: "gearshape") }
                }
                .accessibilityIdentifier("settings")
            }
        }
        .sensoryFeedback(.impact, trigger: status.appsAreOpen)
    }

    private var chooseApps: some View {
        ChooseAppsSection(protection: blocking.protection) { wantsToChooseApps = true }
    }

    private func showSettings(_ path: [SettingsPage] = []) {
        settings = blocking.state.settings
        settingsPath = path
        isShowingSettings = true
    }

    @ViewBuilder
    private func question(_ wait: Wait) -> some View {
        switch wait.way {
        case .session:
            SessionPicker(
                choices: blocking.choices(at: .now), preselected: blocking.state.lastChosenMinutes,
                reach: blocking.reach(at: .now), offers: today.offersForAfterwards(at: .now),
                underWay: today.plan(at: .now)?.offer, wait: wait,
                statusAfter: { blocking.statusAfterSession(minutes: $0) }
            ) { minutes, afterwards in
                enter(after: wait) {
                    try blocking.startSession(minutes: minutes, after: wait)
                    if let end = blocking.state.sessionEnd { today.planForAfterwards(afterwards, from: end) }
                }
            }
        case .reminder:
            ReminderQuestion(minutes: blocking.state.reminderMinutes, reach: blocking.reach(at: .now), wait: wait) {
                enter(after: wait) {
                    try blocking.goOn(after: wait)
                    if let end = blocking.state.sessionEnd { today.setAside(until: end) }
                }
            }
        case .emergencyPass:
            PassQuestion(wait: wait) {
                enter(after: wait) { try blocking.useEmergencyPass(after: wait) }
            }
        }
    }

    private func enter(after wait: Wait, _ change: () throws -> Void) {
        // Whoever tapped until the button worked may tap once more while the question closes.
        guard self.wait == wait else { return }
        do {
            try change()
            closeQuestion()
        } catch {
            // The question stays, so nobody has to wait once more for a mistake that isn't theirs.
            startFailed = true
        }
    }

    private func closeQuestion() {
        questionClosesInCode = true
        startFailed = false
        wait = nil
    }

    /// Whoever hides an idea sees it, and the way back, even if the top of the card is off the screen. If it's in view
    /// already, nothing moves.
    private func showUndo(in rows: ScrollViewProxy, _ before: [IdeaID], _ now: [IdeaID]) {
        guard now.count > before.count else { return }
        // The row only exists once this change is through.
        Task { withAnimation(reduceMotion ? nil : .default) { rows.scrollTo(OfferSection.undoRow) } }
    }

    private func start(_ offer: Offer) {
        withAnimation(reduceMotion ? nil : .default) {
            today.start(offer)
            blocking.decideAgainstApps()
            scroll.scrollTo(edge: .top)
        }
        if case .idea(let idea) = offer, idea.opensToDos { onWriteToDo() }
    }

    /// Waddle celebrates at the top, so that's where the screen goes. VoiceOver hears it.
    private func celebrate(_ finish: () -> Void) {
        withAnimation(reduceMotion ? nil : .default) {
            finish()
            scroll.scrollTo(edge: .top)
        }
        let parts: [LocalizedStringResource?] = [.ideasFinishedTitle, today.celebratedStreak(at: .now)?.title]
        AccessibilityNotification.Announcement(parts.compactMap { $0.map { String(localized: $0) } }.joined(separator: " ")).post()
    }
}

/// Keeps what is scrolled up out of the clock.
///
/// Remembers by itself whether the sky is gone. If the screen did, all of its rows would be built again in the middle of
/// scrolling.
struct ClearClock: ViewModifier {
    let status: BlockingStatus?
    let skyHeight: CGFloat
    let clockHeight: CGFloat
    let clockAndBarHeight: CGFloat

    @State private var skyIsGone = false

    /// How far below the clock iOS covers what is scrolled up. Since iOS 26, the bar is higher than that.
    private static let coverHeight: CGFloat = 44

    func body(content: Content) -> some View {
        // Not before the sky is behind the cover completely, or a strip of it would stay below.
        let distance = skyHeight + max(0, clockAndBarHeight - clockHeight - Self.coverHeight)
        content
            .onScrollGeometryChange(for: Bool.self) { [distance] geometry in
                geometry.contentOffset.y + geometry.contentInsets.top >= distance
            } action: { _, isGone in
                skyIsGone = isGone
            }
            .overlay(alignment: .top) {
                ClockCover(status: status, clockHeight: clockHeight)
                    .offset(y: -clockAndBarHeight)
                    .opacity(skyIsGone ? 0 : 1)
            }
            .coversTopEdge(skyIsGone)
    }
}

extension View {
    /// The sky belongs behind the clock. What comes after it doesn't: with the soft edge that iOS 26 chooses by itself,
    /// large text runs through the clock, and the hard one would cover the sky even at the top.
    @ViewBuilder
    func coversTopEdge(_ isCovered: Bool) -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectStyle(.hard, for: .top).scrollEdgeEffectHidden(!isCovered, for: .top)
        } else {
            toolbarBackgroundVisibility(isCovered ? .visible : .hidden, for: .navigationBar)
        }
    }
}
