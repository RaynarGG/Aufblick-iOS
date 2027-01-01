import AufblickCore
import Combine
import FamilyControls
import ManagedSettings
import SwiftData
import SwiftUI
import UIKit

/// Lets UI tests choose light or dark: launch with `-appearance dark`. Setting it through
/// `XCUIDevice` had no effect on the simulator. Release builds always follow the system.
enum DebugAppearance {
    static var colorScheme: ColorScheme? {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "appearance") {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
        #else
        return nil
        #endif
    }
}

extension View {
    /// Shows the app as large as on an iPhone SE, below its clock: launch with `-size small`. The build only has one simulator.
    @ViewBuilder
    func debugSize() -> some View {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "size") == "small" {
            frame(width: 375, height: 647).clipped()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if DEBUG

/// A fixed starting state for previews and UI tests: launch with `-scene pause`.
enum DebugScene: String, CaseIterable {
    /// `setup` is Today without protected apps, and iOS refuses the permission.
    case setup, ready, session, pause, limit
    /// The introduction. The permission is given, unless `-permission denied` says otherwise.
    case firstStart
    /// A break that ends 45 seconds after launch. A slow Mac takes half of that until a test looks at the screen.
    case waking
    /// A session that ends 45 seconds after launch.
    case closing
    /// Only five minutes are left, so the next session of that length is the last one today.
    case lastMinutes
    /// The budget was lowered to less than what was used already.
    case lowered
    /// Someone took back the permission during a break. Asking for it again gives it back.
    case withdrawn

    static var fromLaunchArguments: DebugScene? {
        UserDefaults.standard.string(forKey: "scene").flatMap(DebugScene.init)
    }

    /// One moment for everything a test starts with. As in the app, a plan for afterwards begins exactly when the session
    /// ends, or nobody would draw it again in time.
    static let launch = Date.now

    /// How long the moment to think takes, in seconds: launch with `-wait 0` to skip it, or with a long one to look at it.
    private static var waitLength: Duration? {
        UserDefaults.standard.string(forKey: "wait").flatMap(Double.init).map { .seconds($0) }
    }

    /// Over in every scene but the first start. `-onboarding kept` goes on with what the launch before left behind.
    static func makeOnboarding(isDone: Bool? = nil) -> OnboardingModel {
        let suite = "debug.onboarding"
        let isKept = UserDefaults.standard.string(forKey: "onboarding") == "kept"
        let store = OnboardingStore(defaults: isKept ? UserDefaults(suiteName: suite) ?? .standard : emptyDefaults(suite))
        if isDone ?? (fromLaunchArguments != .firstStart) {
            var onboarding = Onboarding()
            onboarding.finish()
            store.save(onboarding)
        }
        return OnboardingModel(store: store, toDoFile: nil)
    }

    static func makeToday(_ toDos: DebugToDos = .empty) -> TodayModel {
        let store = TodayStore(defaults: emptyDefaults("debug.today"))
        store.save(choices)
        if toDos.isKnownFromLastVisit {
            store.save(Agenda(today: choices, toDos: ToDoList(items: DebugToDos.examples)).today)
        }
        let today = TodayModel(store: store, openToDos: toDos.opener())
        // `-doing tidyUp` starts with a plan. Tapping one isn't enough for a test, because the ideas change every day.
        if let offer = offer("doing", from: today) { today.start(offer) }
        // `-afterwards tidyUp` was chosen on the way into the session of the scene.
        if let offer = offer("afterwards", from: today), let end = fromLaunchArguments?.state(now: launch).sessionEnd {
            today.planForAfterwards(offer, from: end)
        }
        return today
    }

    /// An idea by its name, or `toDo` for the first one of the list.
    private static func offer(_ key: String, from today: TodayModel) -> Offer? {
        guard let name = UserDefaults.standard.string(forKey: key) else { return nil }
        return name == "toDo" ? today.agenda.toDos.open.first.map(Offer.init) : IdeaID(rawValue: name).map(Offer.idea)
    }

    /// `-interests sport,music` and `-hidden run,dishes`, or `-hidden all`.
    private static var choices: TodayState {
        func names(_ key: String) -> [String] {
            UserDefaults.standard.string(forKey: key)?.split(separator: ",").map(String.init) ?? []
        }
        var today = TodayState()
        names("interests").compactMap(Interest.init).forEach { today.toggle($0) }
        let hidden = names("hidden")
        (hidden == ["all"] ? IdeaID.allCases : hidden.compactMap(IdeaID.init)).forEach { today.hide($0) }
        return today
    }

    private static func emptyDefaults(_ suite: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    func makeBlocking(reached: DebugReach = .nothing, now: Date = .now) -> BlockingModel {
        let defaults = Self.emptyDefaults("debug.blocking")
        let store = BlockingStateStore(defaults: defaults)
        store.save(state(now: now))
        let startsWithoutApps = self == .setup || self == .firstStart
        var hasPermission = !startsWithoutApps && self != .withdrawn
        let permission = UserDefaults.standard.string(forKey: "permission")
        let isRefused = self == .setup || permission == "denied"
        // `-permission returns`: someone gives it back in the iOS Settings while Aufblick is in the background. With
        // `returnsUnsaid`, iOS never says that it was withdrawn, only that it's missing.
        let returning = permission?.hasPrefix("returns") == true ? WaitForBackground() : nil
        // `-permission late`: iOS doesn't know right after the start that it was given.
        let late = permission == "late" ? LatePermission() : nil
        let gatekeeper = Gatekeeper(
            store: store, reaches: ReachStore(defaults: defaults), shield: DebugShield(), calendar: .autoupdatingCurrent)
        gatekeeper.remember(reached.reach(now: now))
        let stored = startsWithoutApps ? { nil } : DebugApps.fromLaunchArguments.reader()
        var saved: FamilyActivitySelection?
        return BlockingModel(
            gatekeeper: gatekeeper,
            protection: Protection(
                stored: { saved ?? stored() }, save: { saved = $0 },
                permission: {
                    if let late { return late.isKnown ? .given : .missing }
                    if hasPermission || returning?.isOver == true { return .given }
                    return self == .withdrawn && permission != "returnsUnsaid" ? .withdrawn : .missing
                },
                permissionChanges: late?.changes ?? Empty().eraseToAnyPublisher(),
                doubtsStore: PermissionDoubtsStore(defaults: Self.emptyDefaults("debug.protection")),
                requestPermission: {
                    // As if someone said no when iOS asked.
                    if isRefused { throw CancellationError() }
                    hasPermission = true
                }),
            waitLength: Self.waitLength)
    }

    /// With `-method reminders`, the same scene in the other method. Without a break or a budget, `pause` and `limit` look like
    /// `ready` then.
    private static var method: BlockingMethod {
        UserDefaults.standard.string(forKey: "method").flatMap(BlockingMethod.init) ?? .chooseTime
    }

    private func state(now: Date) -> BlockingState {
        var state = stateOfDay(now: now)
        state.method = Self.method
        return state
    }

    private func stateOfDay(now: Date) -> BlockingState {
        let today = DayKey(now, calendar: .current)
        var state = BlockingState(budgetDay: today, budgetUsedMinutes: 15)
        switch self {
        case .setup, .ready:
            break
        case .firstStart:
            state = BlockingState()
        case .session:
            state.sessionStart = now.addingTimeInterval(-4 * 60)
            state.sessionEnd = now.addingTimeInterval(6 * 60)
            state.pauseEnd = now.addingTimeInterval(16 * 60)
        case .pause, .withdrawn:
            state.sessionStart = now.addingTimeInterval(-13 * 60)
            state.sessionEnd = now.addingTimeInterval(-3 * 60)
            state.pauseEnd = now.addingTimeInterval(7 * 60)
        case .waking:
            state.sessionStart = now.addingTimeInterval(-10 * 60)
            state.sessionEnd = now.addingTimeInterval(-5 * 60)
            state.pauseEnd = now.addingTimeInterval(45)
        case .closing:
            state.sessionStart = now.addingTimeInterval(-5 * 60)
            state.sessionEnd = now.addingTimeInterval(45)
            state.pauseEnd = now.addingTimeInterval(6 * 60)
        case .limit:
            state.budgetUsedMinutes = state.dailyBudgetMinutes
        case .lastMinutes:
            state.budgetUsedMinutes = state.dailyBudgetMinutes - 5
        case .lowered:
            state.budgetUsedMinutes = 30
            state.dailyBudgetMinutes = 15
        }
        return state
    }
}

/// What someone reached for on the shield, for previews and UI tests: launch with `-reached example`.
/// Real tokens only exist on an iPhone.
enum DebugReach: String {
    case nothing, example
    /// Stops counting 90 seconds after launch.
    case ending
    /// Looks like a real token, but iOS doesn't know it.
    case unknown

    static var fromLaunchArguments: DebugReach {
        UserDefaults.standard.string(forKey: "reached").flatMap(DebugReach.init) ?? .nothing
    }

    func reach(now: Date) -> Reach? {
        switch self {
        case .nothing: nil
        case .example: Reach(kind: .app, token: Data(), at: now)
        case .ending: Reach(kind: .app, token: Data(), at: now.addingTimeInterval(-3.5 * 60))
        case .unknown:
            Reach(kind: .app, token: Self.unknownToken(0), at: now)
        }
    }

    static func unknownToken(_ number: UInt8) -> Data {
        Data(#"{"data":"\#(Data(repeating: number, count: 128).base64EncodedString())"}"#.utf8)
    }
}

/// The stored choice of apps. With `-apps late`, it can only be read once the app has been in the background, as if iOS had
/// started it before the first unlock. `-apps tooMany` are more than iOS closes, stored by a version that didn't count.
enum DebugApps: String {
    case known, late, tooMany

    static var fromLaunchArguments: DebugApps {
        UserDefaults.standard.string(forKey: "apps").flatMap(DebugApps.init) ?? .known
    }

    func reader() -> () -> FamilyActivitySelection? {
        // Always the same one, as in the app.
        let selection = FamilyActivitySelection.debugExamples(self == .tooMany ? 0...shieldLimit : 0...0)
        guard self == .late else { return { selection } }
        let wait = WaitForBackground()
        return { wait.isOver ? selection : nil }
    }
}

/// Answers instead of Apple's picker, which can't select anything in the simulator: launch with `-picks example`.
enum DebugPicker: String {
    case example
    /// These open Apple's picker, and it counts as if someone had ticked that many apps as well before it closes: one more than iOS
    /// closes, or just as many, without the app of `example`.
    case tooMany, asManyAsFit

    private static var fromLaunchArguments: DebugPicker? {
        UserDefaults.standard.string(forKey: "picks").flatMap(DebugPicker.init)
    }

    static var opensPicker: Bool { fromLaunchArguments != .example }

    static var choice: FamilyActivitySelection? {
        switch fromLaunchArguments {
        case .example: .debugExamples(0...0)
        case .tooMany: .debugExamples(0...shieldLimit)
        case .asManyAsFit: .debugExamples(1...shieldLimit)
        case nil: nil
        }
    }
}

private extension FamilyActivitySelection {
    /// Apps with these numbers, because the simulator can't select any. Their tokens are made up, so this only shows what Aufblick
    /// does with them.
    static func debugExamples(_ numbers: ClosedRange<Int>) -> FamilyActivitySelection {
        var selection = FamilyActivitySelection()
        selection.applicationTokens = Set(numbers.compactMap {
            try? JSONDecoder().decode(ApplicationToken.self, from: DebugReach.unknownToken(UInt8($0)))
        })
        return selection
    }
}

/// Stands in for the icon and name that iOS draws. Real ones may differ in size.
struct DebugReachedLabel: View {
    var body: some View {
        Label {
            Text(verbatim: Locale.current.language.languageCode == .german ? "Beispiel-App" : "Example App")
        } icon: {
            Image(systemName: "app.fill").foregroundStyle(.indigo)
        }
    }
}

/// The user's list for previews and UI tests: launch with `-todos many`.
enum DebugToDos: String {
    case empty, few, many
    /// The list can't be opened. `late` can be once the app has been in the background.
    case broken, late
    /// Like `late`, but someone looked at Today before that, so it knows the first to-do.
    case locked
    /// The list can be opened, but not saved.
    case full
    /// In the real place, but in a file of its own. `newFile` starts with an empty one.
    case file, newFile

    static var fromLaunchArguments: DebugToDos {
        UserDefaults.standard.string(forKey: "todos").flatMap(DebugToDos.init) ?? .empty
    }

    var isKnownFromLastVisit: Bool { self == .locked }

    func opener() -> () -> (any ToDoStorage)? {
        switch self {
        case .empty: return { inMemory([]) }
        case .few: return { inMemory(Array(Self.examples.prefix(2))) }
        case .many: return { inMemory(Self.examples) }
        case .broken: return { nil }
        case .late, .locked:
            let wait = WaitForBackground()
            return { wait.isOver ? inMemory(Self.examples) : nil }
        case .full: return { FullStorage(toDos: Self.examples) }
        case .file: return { ToDoStore.onDisk(named: "Debug") }
        case .newFile: return { emptyFile() }
        }
    }

    private func inMemory(_ toDos: [ToDo]) -> ToDoStore? {
        let store = try? ToDoStore(ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        try? store?.save(toDos)
        return store
    }

    private func emptyFile() -> ToDoStore? {
        let store = ToDoStore.onDisk(named: "Debug")
        try? store?.save([])
        return store
    }

    /// Five open and two finished ones, as the user would write them. Not in the string catalog, because
    /// the app itself never shows them. The same ones for the whole run, because each gets a random id.
    static let examples: [ToDo] = {
        let isGerman = Locale.current.language.languageCode == .german
        let open = isGerman
            ? ["Zahnarzt anrufen", "Pflanzen gießen", "Geschenk für Oma aussuchen", "Fahrrad aufpumpen", "Fotos sortieren"]
            : ["Call the dentist", "Water the plants", "Pick a gift for Grandma", "Pump up the bike", "Sort the photos"]
        let done = isGerman ? ["Paket abholen", "Wäsche aufhängen"] : ["Pick up the parcel", "Hang up the laundry"]
        let yesterday = Date.now.addingTimeInterval(-86_400)
        return (open + done).enumerated().map { index, text in
            ToDo(text: text, position: index, createdAt: yesterday, doneAt: index < open.count ? nil : yesterday)
        }
    }()
}

private struct FullStorage: ToDoStorage {
    let toDos: [ToDo]
    func load() -> [ToDo] { toDos }
    func save(_ toDos: [ToDo]) throws { throw CocoaError(.fileWriteOutOfSpace) }
}

private final class WaitForBackground {
    private(set) var isOver = false

    init() {
        _ = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: nil
        ) { _ in
            MainActor.assumeIsolated { self.isOver = true }
        }
    }
}

/// iOS only says a moment after Aufblick listens that the permission is there. Until then it's missing, however slow the Mac is.
private final class LatePermission {
    private(set) var isKnown = false

    var changes: AnyPublisher<Void, Never> {
        Just(()).delay(for: .seconds(2), scheduler: DispatchQueue.main)
            .handleEvents(receiveOutput: { _ in self.isKnown = true })
            .eraseToAnyPublisher()
    }
}

/// Does nothing, because the simulator has no Screen Time. With `-refuse 1`, it doesn't open the apps the first time.
private final class DebugShield: AppShield {
    private var refusals = UserDefaults.standard.integer(forKey: "refuse")

    func openApps(from start: Date, until end: Date) throws {
        guard refusals > 0 else { return }
        refusals -= 1
        throw CancellationError()
    }

    func closeApps() {}
}
#endif
