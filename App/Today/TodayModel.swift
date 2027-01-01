import AufblickCore
import Foundation
import Observation

/// The first to-do and the ideas on the Today screen, the list in its own tab, and what the user makes of them.
@Observable
final class TodayModel {
    private(set) var agenda: Agenda
    /// Celebrated until the user picks the next thing or leaves.
    private(set) var justFinished: Offer?
    /// Ideas hidden on Today, the latest last. One tap brings them back, until the user moves on.
    private(set) var justHidden: [IdeaID] = []
    private(set) var toDoTrouble: ToDoTrouble?
    /// The row the user opened. Until then it's the first one, which is also what the shield names.
    private var selected: Offer.ID?
    private let store: TodayStore
    private let openToDos: () -> (any ToDoStorage)?
    /// `nil` until the list has been read. Before that, saving would overwrite it.
    private var toDoStore: (any ToDoStorage)?
    private let calendar: Calendar

    init(
        store: TodayStore, calendar: Calendar = .autoupdatingCurrent, openToDos: @escaping () -> (any ToDoStorage)?
    ) {
        self.store = store
        self.calendar = calendar
        self.openToDos = openToDos
        agenda = Agenda(today: TodayState(), toDos: .unread)
        refresh()
    }

    /// Reads the state again, and the list too if that hasn't worked so far.
    func refresh() {
        let today = store.load()
        var toDos = agenda.toDos
        var hasUnsavedChanges = false
        if toDoStore == nil {
            if let opened = openToDos(), let stored = try? opened.load() {
                toDos.putFirst(stored)
                hasUnsavedChanges = toDos.items != ToDoList(items: stored).items
                toDoStore = opened
                toDoTrouble = nil
            } else {
                toDoTrouble = .unreadable
            }
        }
        agenda.reload(today: today, toDos: toDos)
        if agenda.today != today { store.save(agenda.today) }
        if hasUnsavedChanges { saveToDos() }
    }

    func ideas(at now: Date) -> [Idea] { agenda.today.ideas(at: now, calendar: calendar) }
    func hasOtherIdeas(at now: Date) -> Bool { agenda.today.hasOtherIdeas(at: now, calendar: calendar) }
    func energy(at now: Date) -> Energy? { agenda.today.energy(at: now, calendar: calendar) }
    func plan(at now: Date) -> TodayState.Plan? { agenda.today.plan(at: now) }
    func doneCount(at now: Date) -> Int { agenda.doneCount(at: now, calendar: calendar) }
    func offersForAfterwards(at now: Date) -> [Offer] { agenda.offersForAfterwards(at: now, calendar: calendar) }
    /// The only one that Today shows, just like the shield. It's there even if the list can't be opened.
    var firstToDo: Offer? { agenda.today.firstToDo }
    func openOffer(at now: Date) -> Offer? { agenda.today.openOffer(selected: selected, at: now, calendar: calendar) }

    // MARK: Today

    func open(_ offer: Offer) { selected = offer.id }
    func setEnergy(_ energy: Energy) { changeOffers { $0.setEnergy(energy, at: .now, calendar: calendar) } }
    func showOtherIdeas() { changeOffers { $0.showOtherIdeas(at: .now, calendar: calendar) } }
    func cancel() { changeOffers { $0.cancel() } }

    func start(_ offer: Offer) {
        justFinished = nil
        justHidden = []
        change { $0.start(offer, at: .now) }
    }

    /// What someone chose on the way into the apps, or `nil` to decide later. It counts once the session is over.
    func planForAfterwards(_ offer: Offer?, from end: Date) {
        if offer != nil {
            justFinished = nil
            justHidden = []
        }
        change { $0.planForAfterwards(offer, from: end) }
    }

    /// With Reminders: what is under way waits for the next one.
    func setAside(until reminder: Date) {
        change { $0.setAside(until: reminder, at: .now) }
    }

    /// The apps are closed, so "afterwards" is now.
    func bringPlanForward() {
        change { $0.bringPlanForward(at: .now) }
    }

    func finish() {
        var finished: Offer?
        change { finished = $0.finish(at: .now, calendar: calendar) }
        justFinished = finished
    }

    /// The next visit starts with fresh ideas and the first row open, on the shield and in the app.
    func leave() {
        selected = nil
        showOtherIdeas()
    }

    // MARK: What the user likes

    var interests: Set<Interest> { agenda.today.interests }
    var hidden: [IdeaID] { agenda.today.hidden }
    /// Why there may be no ideas: the only ones that would fit are hidden.
    func hidesFittingIdeas(at now: Date) -> Bool { agenda.today.hidesFittingIdeas(at: now, calendar: calendar) }

    func toggle(_ interest: Interest) { changeOffers { $0.toggle(interest) } }

    func hide(_ idea: IdeaID) {
        let hiddenBefore = justHidden
        changeOffers { $0.hide(idea) }
        justHidden = hiddenBefore + [idea]
    }

    func undoHide() {
        if let idea = justHidden.last { showAgain(idea) }
    }

    func showAgain(_ idea: IdeaID) {
        change { $0.changeToday { $0.showAgain(idea) } }
        justHidden.removeAll { $0 == idea }
    }

    /// Checks off the first to-do right on Today.
    func finishFirstToDo() {
        guard let toDo = firstToDo, case .toDo(let id, _) = toDo else { return }
        change { $0.check(id, at: .now) }
        justFinished = toDo
    }

    // MARK: The list

    func add(_ text: String) {
        var finished: Offer?
        change { finished = $0.add(text, at: .now, calendar: calendar) }
        // Further to-dos don't end the celebration.
        if let finished { justFinished = finished }
    }

    /// In its tab, only what was the plan is celebrated on Today.
    func check(_ id: ToDo.ID) {
        if let plan = plan(at: .now)?.offer, plan.id == .toDo(id) { justFinished = plan }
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
        // With other ideas on screen, one that comes back might not show up.
        justHidden = []
        change { $0.changeToday(update) }
    }

    private func change(_ update: (inout Agenda) -> Void) {
        let before = agenda
        var after = before
        update(&after)
        agenda = after
        if after.today != before.today { store.save(after.today) }
        if after.toDos.items != before.toDos.items { saveToDos() }
    }

    private func saveToDos() {
        guard let toDoStore else { return }
        toDoTrouble = (try? toDoStore.save(agenda.toDos.items)) == nil ? .notSaved : nil
    }
}

/// Why the list only exists in memory for now.
enum ToDoTrouble {
    /// It's still there but can't be opened, so nothing may be written over it.
    case unreadable
    case notSaved
}

extension TodayModel {
    static func live() -> TodayModel {
        #if DEBUG
        if DebugScene.fromLaunchArguments != nil { return DebugScene.makeToday(.fromLaunchArguments) }
        #endif
        return TodayModel(store: .live()) { ToDoStore.onDisk() }
    }
}
