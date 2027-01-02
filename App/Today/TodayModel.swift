import AufblickCore
import Foundation
import Observation

/// The first to-do, a habit and the ideas on the Today screen, the two lists in their own tabs, and what the user makes of them.
@Observable
final class TodayModel {
    private(set) var agenda: Agenda
    /// Celebrated until the user picks the next thing or leaves.
    private(set) var justFinished: Offer?
    /// Whether that was the first thing of its day, so the streak grew with it.
    private var streakJustGrew = false
    /// Ideas hidden on Today, the latest last. One tap brings them back, until the user moves on.
    private(set) var justHidden: [IdeaID] = []
    private(set) var toDoTrouble: ListTrouble?
    private(set) var habitTrouble: ListTrouble?
    private(set) var streakTrouble: ListTrouble?
    /// The row the user opened. Until then it's the first one, which is also what the shield names.
    private var selected: Offer.ID?
    private let store: TodayStore
    private let openToDos: () -> (any ToDoStorage)?
    /// `nil` until the list has been read. Before that, saving would overwrite it.
    private var toDoStore: (any ToDoStorage)?
    private let habitStorage: Storage<HabitList>
    /// Not before the habits have been read either.
    private var canSaveHabits = false
    private let dayStorage: Storage<DayRecord>
    private var canSaveDays = false
    private let calendar: Calendar

    init(
        store: TodayStore, habits: Storage<HabitList>, days: Storage<DayRecord>, calendar: Calendar = .autoupdatingCurrent,
        openToDos: @escaping () -> (any ToDoStorage)?
    ) {
        self.store = store
        self.calendar = calendar
        self.openToDos = openToDos
        habitStorage = habits
        dayStorage = days
        agenda = Agenda(today: TodayState(), toDos: .unread, habits: .unread, record: .unread, at: .now, calendar: calendar)
        refresh()
    }

    /// Reads the state again, and each list too if that hasn't worked so far.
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
        var habits = agenda.habits
        var hasUnsavedHabits = false
        if !canSaveHabits {
            if let stored = try? habitStorage.load() {
                habits.putFirst(stored.items)
                hasUnsavedHabits = habits.items != stored.items
                canSaveHabits = true
                habitTrouble = nil
            } else {
                habitTrouble = .unreadable
            }
        }
        var record = agenda.record
        let storedRecord = canSaveDays ? record : try? dayStorage.load()
        if !canSaveDays {
            if let storedRecord { record.read(storedRecord) }
            canSaveDays = storedRecord != nil
            streakTrouble = canSaveDays ? nil : .unreadable
        }
        agenda.reload(today: today, toDos: toDos, habits: habits, record: record, at: .now, calendar: calendar)
        if agenda.today != today { store.save(agenda.today) }
        if hasUnsavedChanges { saveToDos() }
        if hasUnsavedHabits { saveHabits() }
        // After an update, the days from before come along here.
        if agenda.record != storedRecord { saveDays() }
        // There may be room again by now.
        if toDoTrouble == .notSaved { saveToDos() }
        if habitTrouble == .notSaved { saveHabits() }
        if streakTrouble == .notSaved { saveDays() }
    }

    func ideas(at now: Date) -> [Idea] { agenda.today.ideas(at: now, calendar: calendar) }
    func hasOtherIdeas(at now: Date) -> Bool { agenda.today.hasOtherIdeas(at: now, calendar: calendar) }
    func energy(at now: Date) -> Energy? { agenda.today.energy(at: now, calendar: calendar) }
    func plan(at now: Date) -> TodayState.Plan? { agenda.today.plan(at: now) }
    func doneCount(at now: Date) -> Int { agenda.doneCount(at: now, calendar: calendar) }
    func offersForAfterwards(at now: Date) -> [Offer] { agenda.offersForAfterwards(at: now, calendar: calendar) }
    /// The only one that Today shows, just like the shield. It's there even if the list can't be opened.
    var firstToDo: Offer? { agenda.today.firstToDo }
    func habit(at now: Date) -> Offer? { agenda.today.habit(at: now, calendar: calendar) }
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
        change { $0.planForAfterwards(offer, from: end, at: .now) }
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
        changeAndCelebrate { finished = $0.finish(at: .now, calendar: calendar) }
        justFinished = finished
    }

    /// The streak as it is after the first thing of a day, as long as that is celebrated.
    func celebratedStreak(at now: Date) -> Streak? {
        justFinished != nil && streakJustGrew && canSaveDays ? streak(at: now) : nil
    }

    func streak(at now: Date) -> Streak { agenda.record.streak(on: day(at: now)) }

    private func changeAndCelebrate(_ update: (inout Agenda) -> Void) {
        let days = agenda.record.days.count
        change(update)
        streakJustGrew = agenda.record.days.count > days
    }

    /// The next visit starts with fresh ideas, the next habit and the first row open, on the shield and in the app.
    func leave() {
        selected = nil
        justFinished = nil
        justHidden = []
        change { $0.leave(at: .now, calendar: calendar) }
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

    /// Checks off the first to-do or the habit right on Today.
    func checkOff(_ offer: Offer) {
        changeAndCelebrate {
            switch offer {
            case .idea: break // Ideas have no circle.
            case .toDo(let id, _): $0.check(id, at: .now, calendar: calendar)
            case .habit(let id, _): $0.checkHabit(id, on: day(at: .now), at: .now, calendar: calendar)
            }
        }
        justFinished = offer
    }

    // MARK: The to-dos

    func add(_ text: String) {
        var finished: Offer?
        let grew = streakJustGrew
        changeAndCelebrate { finished = $0.add(text, at: .now, calendar: calendar) }
        // Further to-dos don't end the celebration.
        if let finished { justFinished = finished } else { streakJustGrew = grew }
    }

    /// In its tab, only what was the plan is celebrated on Today.
    func check(_ id: ToDo.ID) {
        let plan = plan(at: .now)?.offer
        check(plan, isPlan: plan?.id == .toDo(id)) { $0.check(id, at: .now, calendar: calendar) }
    }

    func uncheck(_ id: ToDo.ID) {
        if justFinished?.id == .toDo(id) { justFinished = nil }
        change { $0.uncheck(id, at: .now, calendar: calendar) }
    }

    func rename(_ id: ToDo.ID, to text: String) { change { $0.changeToDos { $0.rename(id, to: text) } } }
    func delete(_ id: ToDo.ID) { change { $0.changeToDos { $0.delete(id) } } }
    func undoDelete() { change { $0.changeToDos { $0.undoDelete() } } }
    func forgetDeleted() { change { $0.changeToDos { $0.forgetDeleted() } } }
    func moveToDo(_ id: ToDo.ID, by steps: Int) { change { $0.changeToDos { $0.move(id, by: steps) } } }
    func moveToDos(from offsets: IndexSet, to target: Int) {
        change { $0.changeToDos { $0.move(fromOffsets: offsets, toOffset: target) } }
    }

    // MARK: The habits

    /// The day that the habits are shown for.
    func day(at now: Date) -> DayKey { DayKey(now, calendar: calendar) }

    func addHabit(_ text: String) { changeHabits { $0.add(text, on: day(at: .now)) } }

    /// In its tab, only what was the plan is celebrated on Today.
    func checkHabit(_ id: Habit.ID) {
        let plan = plan(at: .now)?.offer
        check(plan, isPlan: plan?.id == .habit(id)) {
            $0.checkHabit(id, on: day(at: .now), at: .now, calendar: calendar)
        }
    }

    func uncheckHabit(_ id: Habit.ID) {
        if justFinished?.id == .habit(id) { justFinished = nil }
        change { $0.uncheckHabit(id, on: day(at: .now), at: .now, calendar: calendar) }
    }

    func renameHabit(_ id: Habit.ID, to text: String) { changeHabits { $0.rename(id, to: text) } }
    func setWeekdays(_ weekdays: Set<Weekday>, of id: Habit.ID) {
        changeHabits { $0.setWeekdays(weekdays, of: id, from: day(at: .now)) }
    }
    func deleteHabit(_ id: Habit.ID) { changeHabits { $0.delete(id) } }
    func undoDeleteHabit() { changeHabits { $0.undoDelete() } }
    func forgetDeletedHabits() { changeHabits { $0.forgetDeleted() } }
    /// Only among those that are shown together.
    func moveHabit(_ id: Habit.ID, by steps: Int, among shown: [Habit.ID]) { changeHabits { $0.move(id, by: steps, among: shown) } }
    func moveHabits(from offsets: IndexSet, to target: Int, among shown: [Habit.ID]) {
        changeHabits { $0.move(fromOffsets: offsets, toOffset: target, among: shown) }
    }

    private func check(_ plan: Offer?, isPlan: Bool, _ update: (inout Agenda) -> Void) {
        guard isPlan else { return change(update) }
        changeAndCelebrate(update)
        justFinished = plan
    }

    private func changeHabits(_ update: (inout HabitList) -> Void) {
        change { $0.changeHabits(at: .now, calendar: calendar, update) }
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
        if after.habits.items != before.habits.items { saveHabits() }
        if after.record != before.record { saveDays() }
    }

    private func saveToDos() {
        guard let toDoStore else { return }
        toDoTrouble = (try? toDoStore.save(agenda.toDos.items)) == nil ? .notSaved : nil
    }

    private func saveHabits() {
        guard canSaveHabits else { return }
        habitTrouble = (try? habitStorage.save(agenda.habits)) == nil ? .notSaved : nil
    }

    private func saveDays() {
        guard canSaveDays else { return }
        streakTrouble = (try? dayStorage.save(agenda.record)) == nil ? .notSaved : nil
    }
}

extension TodayModel {
    static func live() -> TodayModel {
        #if DEBUG
        if DebugScene.fromLaunchArguments != nil {
            return DebugScene.makeToday(.fromLaunchArguments, habits: .fromLaunchArguments, streak: .fromLaunchArguments)
        }
        #endif
        return TodayModel(
            store: .live(), habits: UserFile.habits.storage(empty: HabitList()), days: UserFile.days.storage(empty: DayRecord())
        ) { ToDoStore.onDisk() }
    }
}
