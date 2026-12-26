import AufblickCore
import FamilyControls
import SwiftData
import SwiftUI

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

#if DEBUG

/// A fixed starting state for previews and UI tests: launch with `-scene pause`.
enum DebugScene: String, CaseIterable {
    case setup, ready, session, pause, limit
    /// A break that ends a few seconds after launch.
    case waking

    static var fromLaunchArguments: DebugScene? {
        UserDefaults.standard.string(forKey: "scene").flatMap(DebugScene.init)
    }

    static func makeToday(_ toDos: DebugToDos = .empty) -> TodayModel {
        TodayModel(store: TodayStore(defaults: emptyDefaults("debug.today")), toDoStore: toDos.makeStore())
    }

    private static func emptyDefaults(_ suite: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    func makeBlocking(now: Date = .now) -> BlockingModel {
        let store = BlockingStateStore(defaults: Self.emptyDefaults("debug.blocking"))
        store.save(state(now: now))
        return BlockingModel(
            gatekeeper: Gatekeeper(store: store, shield: InactiveShield(), calendar: .autoupdatingCurrent),
            protection: Protection(selection: FamilyActivitySelection(), isAuthorized: false, save: { _ in }),
            needsNoSetup: self != .setup)
    }

    private func state(now: Date) -> BlockingState {
        let today = DayKey(now, calendar: .current)
        var state = BlockingState(budgetDay: today, budgetUsedMinutes: 15)
        switch self {
        case .setup, .ready:
            break
        case .session:
            state.sessionStart = now.addingTimeInterval(-4 * 60)
            state.sessionEnd = now.addingTimeInterval(6 * 60)
            state.pauseEnd = now.addingTimeInterval(16 * 60)
        case .pause:
            state.sessionStart = now.addingTimeInterval(-13 * 60)
            state.sessionEnd = now.addingTimeInterval(-3 * 60)
            state.pauseEnd = now.addingTimeInterval(7 * 60)
        case .waking:
            state.sessionStart = now.addingTimeInterval(-10 * 60)
            state.sessionEnd = now.addingTimeInterval(-5 * 60)
            state.pauseEnd = now.addingTimeInterval(15)
        case .limit:
            state.budgetUsedMinutes = state.dailyBudgetMinutes
        }
        return state
    }
}

/// The user's list for previews and UI tests: launch with `-todos many`.
enum DebugToDos: String {
    case empty, few, many
    /// The list can't be saved.
    case broken
    /// In the real place, but in a file of its own. `newFile` starts with an empty one.
    case file, newFile

    static var fromLaunchArguments: DebugToDos {
        UserDefaults.standard.string(forKey: "todos").flatMap(DebugToDos.init) ?? .empty
    }

    func makeStore() -> ToDoStore? {
        switch self {
        case .empty: inMemory([])
        case .few: inMemory(Array(examples.prefix(2)))
        case .many: inMemory(examples)
        case .broken: nil
        case .file: .onDisk(named: "Debug")
        case .newFile: emptyFile()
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
    /// the app itself never shows them.
    private var examples: [ToDo] {
        let isGerman = Locale.current.language.languageCode == .german
        let open = isGerman
            ? ["Zahnarzt anrufen", "Pflanzen gießen", "Geschenk für Oma aussuchen", "Fahrrad aufpumpen", "Fotos sortieren"]
            : ["Call the dentist", "Water the plants", "Pick a gift for Grandma", "Pump up the bike", "Sort the photos"]
        let done = isGerman ? ["Paket abholen", "Wäsche aufhängen"] : ["Pick up the parcel", "Hang up the laundry"]
        let yesterday = Date.now.addingTimeInterval(-86_400)
        return (open + done).enumerated().map { index, text in
            ToDo(text: text, position: index, createdAt: yesterday, doneAt: index < open.count ? nil : yesterday)
        }
    }
}

/// Does nothing, because the simulator has no Screen Time.
struct InactiveShield: AppShield {
    func openApps(from start: Date, until end: Date) {}
    func closeApps() {}
}
#endif
