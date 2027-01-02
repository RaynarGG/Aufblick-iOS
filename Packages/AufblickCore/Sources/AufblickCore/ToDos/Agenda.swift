import Foundation

/// The user's own lists together with the ideas of the day. Every change goes through here, so the shield, which only sees
/// `TodayState`, always names what Today opens with. Of the to-dos, that's the first open one or the planned one, of the habits
/// those whose turn it can be. The rest stays in its own tab.
public struct Agenda: Equatable, Sendable {
    /// How many offers for afterwards the question on the way into the apps has.
    public static let afterwardsCount = 3

    public private(set) var today: TodayState
    public private(set) var toDos: ToDoList
    public private(set) var habits: HabitList
    /// The days on which something was finished.
    public private(set) var record: DayRecord
    /// Ended because its to-do or habit was deleted. Not stored, just like the deleted one itself.
    private var deletedPlan: TodayState.Plan?

    public init(today: TodayState, toDos: ToDoList, habits: HabitList, record: DayRecord, at now: Date, calendar: Calendar) {
        self.today = today
        self.toDos = toDos
        self.habits = habits
        self.record = record
        followLists()
        self.today.lineUp(habits, at: now, calendar: calendar)
        addEarlierDays(at: now, calendar: calendar)
    }

    /// Takes over what is stored by now. A deletion can still be undone afterwards, together with its plan.
    public mutating func reload(
        today: TodayState, toDos: ToDoList, habits: HabitList, record: DayRecord, at now: Date, calendar: Calendar
    ) {
        self.today = today
        self.toDos = toDos
        self.habits = habits
        self.record = record
        followLists()
        self.today.lineUp(habits, at: now, calendar: calendar)
        addEarlierDays(at: now, calendar: calendar)
    }

    /// Before there was a streak, only the to-dos and today's ideas remembered when they were done. Nobody should start from nothing
    /// because of an update.
    private mutating func addEarlierDays(at now: Date, calendar: Calendar) {
        // The stored one may know them already. In another time zone, the same to-do can lie on another day.
        guard !record.isUnread else { return }
        let today = DayKey(now, calendar: calendar)
        let toDos = toDos.items.compactMap { toDo in toDo.doneAt.map { (Offer.ID.toDo(toDo.id), DayKey($0, calendar: calendar)) } }
        record.addEarlier(
            toDos + self.today.done(at: now, calendar: calendar).map { (.idea($0), today) }, isAll: !self.toDos.isUnread)
        record.forget(on: today)
    }

    private mutating func followLists() { today.follow(toDos, habits, deleted: &deletedPlan) }

    /// What the question on the way into the apps offers for afterwards: whatever is under way already, then the
    /// first to-do, one habit, further to-dos and the ideas from Today. A to-do can be big, so there's always a small idea
    /// among them.
    public func offersForAfterwards(at now: Date, calendar: Calendar) -> [Offer] {
        let plan = today.plan(at: now)?.offer
        let ideas = today.ideas(at: now, calendar: calendar).map { Offer.idea($0.id) }
        var hasIdea = ideas.isEmpty
        if case .idea = plan { hasIdea = true }
        let places = Self.afterwardsCount - (plan == nil ? 0 : 1) - (hasIdea ? 0 : 1)
        // The first one is there even if the list can't be read, just as on Today.
        let first = today.firstToDo
        // Never more than one, just as on Today.
        var habit = today.habit(at: now, calendar: calendar)
        if case .habit = plan { habit = nil }
        let own = ([first, habit].compactMap(\.self) + toDos.open.map(Offer.init).filter { $0.id != first?.id })
            .filter { $0.id != plan?.id }.prefix(places)
        return Array(([plan].compactMap(\.self) + own + ideas).prefix(Self.afterwardsCount))
    }

    /// Ideas, to-dos and habits finished today.
    public func doneCount(at now: Date, calendar: Calendar) -> Int {
        record.count(on: DayKey(now, calendar: calendar))
    }

    // MARK: Doing something

    public mutating func start(_ offer: Offer, at now: Date) {
        today.start(offer, at: now)
        deletedPlan = nil
    }

    /// Whoever sets out into the apps takes this along for afterwards, or nothing.
    ///
    /// - Parameter end: When the session is over. The plan counts from then on, so a long session doesn't use it up.
    public mutating func planForAfterwards(_ offer: Offer?, from end: Date, at now: Date) {
        today.planForAfterwards(offer, from: end, at: now)
        deletedPlan = nil
    }

    /// With Reminders, nobody is asked what comes afterwards. What is under way waits for the next reminder, because nothing goes on
    /// behind the apps. Whoever goes on once more without beginning it has chosen the apps, so it's only brought up once.
    public mutating func setAside(until reminder: Date, at now: Date) {
        planForAfterwards(today.plan(at: now).flatMap { $0.hasBegun ? $0.offer : nil }, from: reminder, at: now)
    }

    /// Whenever the apps are closed. Usually that's the time the plan waits for. But Screen Time may have called back a little
    /// early, or someone changed the blocking method, and then that time would only come later.
    public mutating func bringPlanForward(at now: Date) {
        today.bringPlanForward(at: now)
    }

    /// - Returns: What was finished, or `nil` if nothing was under way.
    @discardableResult
    public mutating func finish(at now: Date, calendar: Calendar) -> Offer? {
        guard let plan = today.plan(at: now) else { return nil }
        switch plan.offer {
        case .idea:
            today.finish(at: now, calendar: calendar)
            record.add(plan.offer.id, on: DayKey(now, calendar: calendar))
        case .toDo(let id, _): check(id, at: now, calendar: calendar)
        case .habit(let id, _):
            // Whoever decides on it shortly before midnight does it for that day, even with a session in between. Otherwise that one would be missed, and the next one
            // over before it has begun.
            let day = min(DayKey(now, calendar: calendar), DayKey(plan.chosenAt, calendar: calendar))
            checkHabit(id, on: day, at: now, calendar: calendar)
        }
        return plan.offer
    }

    /// The visit is over. The next one starts with other ideas and the next habit, on the shield and in the app.
    public mutating func leave(at now: Date, calendar: Calendar) {
        today.leave(habits, at: now, calendar: calendar)
    }

    // MARK: Habits

    /// Also ends it as a plan, wherever it was checked off.
    public mutating func checkHabit(_ id: Habit.ID, on day: DayKey, at now: Date, calendar: Calendar) {
        if today.plan(at: now)?.offer.id == .habit(id) { today.cancel() }
        if habits[id] != nil || habits.couldStillAppear(id) { record.add(.habit(id), on: day) }
        changeHabits(at: now, calendar: calendar) { $0.check(id, on: day) }
    }

    public mutating func uncheckHabit(_ id: Habit.ID, on day: DayKey, at now: Date, calendar: Calendar) {
        record.takeBack(.habit(id), on: day)
        changeHabits(at: now, calendar: calendar) { $0.uncheck(id, on: day) }
    }

    public mutating func changeHabits(at now: Date, calendar: Calendar, _ change: (inout HabitList) -> Void) {
        change(&habits)
        followLists()
        today.lineUp(habits, at: now, calendar: calendar)
    }

    // MARK: The list

    /// - Returns: The idea that asked for a to-do and is finished now, if there was one.
    @discardableResult
    public mutating func add(_ text: String, at now: Date, calendar: Calendar) -> Offer? {
        let count = toDos.items.count
        changeToDos { $0.add(text, at: now) }
        guard toDos.items.count > count, case .idea(let idea) = today.plan(at: now)?.offer, idea.opensToDos
        else { return nil }
        return finish(at: now, calendar: calendar)
    }

    public mutating func check(_ id: ToDo.ID, at now: Date, calendar: Calendar) {
        if toDos.open.contains(where: { $0.id == id }) || toDos.couldStillAppear(id) {
            record.add(.toDo(id), on: DayKey(now, calendar: calendar))
        }
        changeToDos { $0.check(id, at: now) }
    }

    /// What was finished on another day stays finished for the streak.
    public mutating func uncheck(_ id: ToDo.ID, at now: Date, calendar: Calendar) {
        record.takeBack(.toDo(id), on: DayKey(now, calendar: calendar))
        changeToDos { $0.uncheck(id) }
    }

    public mutating func changeToDos(_ change: (inout ToDoList) -> Void) {
        change(&toDos)
        followLists()
    }

    public mutating func changeToday(_ change: (inout TodayState) -> Void) {
        change(&today)
        followLists()
    }
}
