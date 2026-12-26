import AufblickCore
import Foundation
import Observation

/// The to-dos and ideas on the Today screen, and what the user makes of them.
@Observable
final class TodayModel {
    private(set) var agenda: Agenda
    /// Celebrated until the user picks the next thing or leaves.
    private(set) var justFinished: Offer?
    /// `false` if the list only exists in memory, because its file can't be read or written.
    private(set) var savesToDos: Bool
    /// The row the user opened. Until then it's the first one, which is also what the shield names.
    private var selected: Offer.ID?
    private let store: TodayStore
    private let toDoStore: ToDoStore?
    private let calendar: Calendar

    init(store: TodayStore, toDoStore: ToDoStore?, calendar: Calendar = .autoupdatingCurrent) {
        let today = store.load()
        let toDos = toDoStore.flatMap { try? $0.load() }
        let agenda = Agenda(today: today, toDos: ToDoList(items: toDos ?? []))
        self.store = store
        // A list that couldn't be read must not be overwritten with an empty one.
        self.toDoStore = toDos == nil ? nil : toDoStore
        self.calendar = calendar
        self.agenda = agenda
        savesToDos = toDos != nil
        if agenda.today != today { store.save(agenda.today) }
    }

    func ideas(at now: Date) -> [Idea] { agenda.today.ideas(at: now, calendar: calendar) }
    func hasOtherIdeas(at now: Date) -> Bool { agenda.today.hasOtherIdeas(at: now, calendar: calendar) }
    func energy(at now: Date) -> Energy? { agenda.today.energy(at: now, calendar: calendar) }
    func plan(at now: Date) -> TodayState.Plan? { agenda.today.plan(at: now) }
    func doneCount(at now: Date) -> Int { agenda.doneCount(at: now, calendar: calendar) }
    func openOffer(at now: Date) -> Offer? { agenda.openOffer(selected: selected, at: now, calendar: calendar) }

    // MARK: Today

    func open(_ offer: Offer) { selected = offer.id }
    func setEnergy(_ energy: Energy) { changeOffers { $0.setEnergy(energy, at: .now, calendar: calendar) } }
    func showOtherIdeas() { changeOffers { $0.showOtherIdeas(at: .now, calendar: calendar) } }
    func cancel() { changeOffers { $0.cancel() } }

    func start(_ offer: Offer) {
        justFinished = nil
        change { $0.start(offer, at: .now) }
    }

    func finish() {
        var finished: Offer?
        change { finished = $0.finish(at: .now, calendar: calendar) }
        justFinished = finished
    }

    func refresh() { agenda = Agenda(today: store.load(), toDos: agenda.toDos) }

    /// The next visit starts with fresh ideas and the first row open, on the shield and in the app.
    func leave() {
        selected = nil
        showOtherIdeas()
    }

    // MARK: The list

    func add(_ text: String) {
        var finished: Offer?
        change { finished = $0.add(text, at: .now, calendar: calendar) }
        // Further to-dos don't end the celebration.
        if let finished { justFinished = finished }
    }

    func check(_ id: ToDo.ID) {
        justFinished = agenda.toDos.open.first { $0.id == id }.map(Offer.init)
        change { $0.check(id, at: .now) }
    }

    func uncheck(_ id: ToDo.ID) {
        if justFinished?.id == .toDo(id) { justFinished = nil }
        change { $0.uncheck(id) }
    }

    func rename(_ id: ToDo.ID, to text: String) { change { $0.changeToDos { $0.rename(id, to: text) } } }
    func delete(_ id: ToDo.ID) { change { $0.changeToDos { $0.delete(id) } } }
    func undoDelete() { change { $0.changeToDos { $0.undoDelete() } } }
    func forgetDeleted() { change { $0.changeToDos { $0.forgetDeleted() } } }
    func moveToDo(_ id: ToDo.ID, by steps: Int) { change { $0.changeToDos { $0.move(id, by: steps) } } }
    func moveToDos(from offsets: IndexSet, to target: Int) {
        change { $0.changeToDos { $0.move(fromOffsets: offsets, toOffset: target) } }
    }

    // MARK: Saving

    private func changeOffers(_ update: (inout TodayState) -> Void) {
        justFinished = nil
        change { $0.changeToday(update) }
    }

    private func change(_ update: (inout Agenda) -> Void) {
        let before = agenda
        var after = before
        update(&after)
        agenda = after
        if after.today != before.today { store.save(after.today) }
        guard after.toDos.items != before.toDos.items, let toDoStore else { return }
        savesToDos = (try? toDoStore.save(after.toDos.items)) != nil
    }
}

extension TodayModel {
    static func live() -> TodayModel {
        #if DEBUG
        if DebugScene.fromLaunchArguments != nil { return DebugScene.makeToday(.fromLaunchArguments) }
        #endif
        return TodayModel(store: .live(), toDoStore: .onDisk())
    }
}
