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
        return OnboardingModel(store: store, files: [])
    }

    static func makeToday(_ toDos: DebugToDos = .empty, habits: DebugHabits = .empty, streak: DebugStreak = .days(0)) -> TodayModel {
        let store = TodayStore(defaults: emptyDefaults("debug.today"))
        store.save(choices)
        if toDos.isKnownFromLastVisit || habits.isKnownFromLastVisit {
            store.save(Agenda(
                today: choices, toDos: ToDoList(items: toDos.isKnownFromLastVisit ? DebugToDos.examples : []),
                habits: habits.isKnownFromLastVisit ? DebugHabits.examples : HabitList(), record: DayRecord(), at: launch, calendar: .current).today)
        }
        let today = TodayModel(store: store, habits: habits.storage(), days: streak.storage(), openToDos: toDos.opener())
        // `-doing tidyUp` starts with a plan. Tapping one isn't enough for a test, because the ideas change every day.
        if let offer = offer("doing", from: today) { today.start(offer) }
        // `-afterwards tidyUp` was chosen on the way into the session of the scene.
        if let offer = offer("afterwards", from: today), let end = fromLaunchArguments?.state(now: launch).sessionEnd {
            today.planForAfterwards(offer, from: end)
        }
        return today
    }

    /// An idea by its name, or `toDo` or `habit` for the first one of that list.
    private static func offer(_ key: String, from today: TodayModel) -> Offer? {
        guard let name = UserDefaults.standard.string(forKey: key) else { return nil }
        return switch name {
        case "toDo": today.agenda.toDos.open.first.map(Offer.init)
        case "habit": today.agenda.habits.items.first.map(Offer.init)
        default: IdeaID(rawValue: name).map(Offer.idea)
        }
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

/// The user's habits for previews and UI tests: launch with `-habits many`.
enum DebugHabits: String {
    case empty, one, few, many
    /// As with the to-dos.
    case broken, late, locked, full, file, newFile
    /// There's room again once the app was in the background.
    case fullAtFirst

    static var fromLaunchArguments: DebugHabits {
        UserDefaults.standard.string(forKey: "habits").flatMap(DebugHabits.init) ?? .empty
    }

    var isKnownFromLastVisit: Bool { self == .locked }

    func storage() -> Storage<HabitList> {
        switch self {
        case .empty: return Self.inMemory(HabitList())
        case .one: return Self.inMemory(Self.only(1))
        case .few: return Self.inMemory(Self.only(2))
        case .many: return Self.inMemory(Self.examples)
        case .broken: return Storage(load: { throw CocoaError(.fileReadCorruptFile) }, save: { _ in })
        case .late, .locked:
            let wait = WaitForBackground()
            return Storage {
                guard wait.isOver else { throw CocoaError(.fileReadNoPermission) }
                return Self.examples
            } save: { _ in }
        case .full: return Storage(load: { Self.examples }, save: { _ in throw CocoaError(.fileWriteOutOfSpace) })
        case .fullAtFirst:
            let wait = WaitForBackground()
            return Storage(load: { Self.examples }, save: { _ in if !wait.isOver { throw CocoaError(.fileWriteOutOfSpace) } })
        case .file: return UserFile.habits.storage(empty: HabitList(), prefix: "Debug")
        case .newFile:
            if let url = UserFile.habits.url(prefix: "Debug") { try? FileManager.default.removeItem(at: url) }
            return UserFile.habits.storage(empty: HabitList(), prefix: "Debug")
        }
    }

    private static func inMemory(_ habits: HabitList) -> Storage<HabitList> { Storage(load: { habits }, save: { _ in }) }

    private static func only(_ count: Int) -> HabitList {
        var habits = examples
        for habit in habits.items.dropFirst(count) { habits.delete(habit.id) }
        habits.forgetDeleted()
        return habits
    }

    /// Two for every day, one for today's weekday and two others, and one for all other days. Like the to-dos, they aren't in the
    /// string catalog. The first one was done on most of the last forty days, but not today.
    static let examples: HabitList = {
        let isGerman = Locale.current.language.languageCode == .german
        let texts = isGerman
            ? ["Zehn Seiten lesen", "Abends das Handy weglegen", "Laufen gehen", "Oma anrufen"]
            : ["Read ten pages", "Put the phone away at night", "Go for a run", "Call Grandma"]
        let launch = DebugScene.launch
        func day(_ ago: Int) -> DayKey {
            DayKey(Calendar.current.date(byAdding: .day, value: -ago, to: launch) ?? .now, calendar: .current)
        }
        var habits = HabitList()
        habits.add(texts.joined(separator: "\n"), on: day(40))
        let ids = habits.items.map(\.id), today = Calendar.current.component(.weekday, from: launch)
        func weekday(_ ahead: Int) -> Weekday { Weekday(rawValue: (today - 1 + ahead) % 7 + 1) ?? .monday }
        habits.setWeekdays([weekday(0), weekday(2), weekday(4)], of: ids[2], from: day(40))
        habits.setWeekdays([weekday(1), weekday(3)], of: ids[3], from: day(40))
        for ago in 1...40 where ![6, 7, 15, 24, 25, 26].contains(ago) { habits.check(ids[0], on: day(ago)) }
        for ago in [3, 7, 14, 21] { habits.check(ids[2], on: day(ago)) }
        return habits
    }()
}

/// The days on which something was finished: launch with `-streak 3` for the last three before today, and five in a row some time ago.
enum DebugStreak {
    case days(Int)
    case broken, file, newFile

    static var fromLaunchArguments: DebugStreak {
        switch UserDefaults.standard.string(forKey: "streak") {
        case "broken": .broken
        case "file": .file
        case "newFile": .newFile
        case let count: .days(count.flatMap(Int.init) ?? 0)
        }
    }

    func storage() -> Storage<DayRecord> {
        switch self {
        case .days(let count):
            let record = count == 0 ? DayRecord() : Self.record(Array(1...count) + Array(count + 2...count + 6))
            return Storage(load: { record }, save: { _ in })
        case .broken: return Storage(load: { throw CocoaError(.fileReadCorruptFile) }, save: { _ in })
        case .file: return UserFile.days.storage(empty: DayRecord(), prefix: "Debug")
        case .newFile:
            if let url = UserFile.days.url(prefix: "Debug") { try? FileManager.default.removeItem(at: url) }
            return UserFile.days.storage(empty: DayRecord(), prefix: "Debug")
        }
    }

    /// Written like the file, because only the rules add days.
    private static func record(_ ago: [Int]) -> DayRecord {
        let days = ago.compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: DebugScene.launch) }
            .map { DayKey($0, calendar: .current).value }
        let json = ["days": days]
        return (try? JSONDecoder().decode(DayRecord.self, from: JSONEncoder().encode(json))) ?? DayRecord()
    }
}

/// Stands in for WhatsApp, which the simulator doesn't have: launch with `-whatsapp installed`. Without the argument, iOS is asked.
enum DebugWhatsApp: String {
    /// The iOS Settings open instead, so the tests see that someone really leaves Aufblick.
    case installed
    case missing
    /// It's there, but iOS doesn't open it.
    case refused
    /// Someone installs it while Aufblick is in the background.
    case late

    static var fromLaunchArguments: DebugWhatsApp? {
        UserDefaults.standard.string(forKey: "whatsapp").flatMap(DebugWhatsApp.init)
    }

    /// The same one for every time the page opens.
    private static let wait = WaitForBackground()

    var whatsApp: WhatsApp {
        let wait = Self.wait
        return WhatsApp(
            isInstalled: { self == .late ? wait.isOver : self != .missing },
            copy: { pack in
                // The real pasteboard, or nobody would notice before a real iPhone that nothing arrives there.
                WhatsApp.putOnPasteboard(pack)
                precondition(UIPasteboard.general.data(forPasteboardType: WhatsApp.pasteboardType) == pack)
            },
            open: {
                guard self != .refused, let settings = URL(string: UIApplication.openSettingsURLString) else { return false }
                return await UIApplication.shared.open(settings)
            })
    }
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
