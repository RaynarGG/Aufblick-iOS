import Foundation

/// The user's own list together with the ideas of the day. Every change goes through here, so the shield,
/// which only sees `TodayState`, always names what Today opens with.
public struct Agenda: Equatable, Sendable {
    /// How many to-dos Today shows. More would turn the way out of an app into a list to work through.
    public static let toDoCount = 3
    /// How many offers for afterwards the question on the way into the apps has.
    public static let afterwardsCount = 3

    public private(set) var today: TodayState
    public private(set) var toDos: ToDoList
    /// Ended because its to-do was deleted. Not stored, just like the deleted to-do itself.
    private var deletedPlan: TodayState.Plan?

    public init(today: TodayState, toDos: ToDoList) {
        self.today = today
        self.toDos = toDos
        self.today.follow(toDos, deleted: &deletedPlan)
    }

    /// Takes over what is stored by now. A deletion can still be undone afterwards, together with its plan.
    public mutating func reload(today: TodayState, toDos: ToDoList) {
        self.today = today
        self.toDos = toDos
        self.today.follow(toDos, deleted: &deletedPlan)
    }

    // MARK: What Today shows

    public var toDosOnToday: [ToDo] { Array(toDos.open.prefix(Self.toDoCount)) }

    /// The one row that is open and carries the main button: what the user tapped, or else the first
    /// to-do, or else the first idea.
    public func openOffer(selected: Offer.ID?, at now: Date, calendar: Calendar) -> Offer? {
        let offers = toDosOnToday.map(Offer.init) + today.ideas(at: now, calendar: calendar).map { .idea($0.id) }
        return offers.first { $0.id == selected } ?? offers.first
    }

    /// What the question on the way into the apps offers for afterwards: whatever is under way already, then the first
    /// to-dos and the ideas from Today. A to-do can be big, so there's always a small idea among them.
    public func offersForAfterwards(at now: Date, calendar: Calendar) -> [Offer] {
        let plan = today.plan(at: now)?.offer
        let ideas = today.ideas(at: now, calendar: calendar).map { Offer.idea($0.id) }
        var hasIdea = ideas.isEmpty
        if case .idea = plan { hasIdea = true }
        let places = Self.afterwardsCount - (plan == nil ? 0 : 1) - (hasIdea ? 0 : 1)
        let own = toDos.open.map(Offer.init).filter { $0.id != plan?.id }.prefix(places)
        return Array(([plan].compactMap(\.self) + own + ideas).prefix(Self.afterwardsCount))
    }

    /// Ideas and to-dos finished today.
    public func doneCount(at now: Date, calendar: Calendar) -> Int {
        today.done(at: now, calendar: calendar).count + toDos.doneCount(at: now, calendar: calendar)
    }

    // MARK: Doing something

    public mutating func start(_ offer: Offer, at now: Date) {
        today.start(offer, at: now)
        deletedPlan = nil
    }

    /// Whoever sets out into the apps takes this along for afterwards, or nothing.
    ///
    /// - Parameter end: When the session is over. The plan counts from then on, so a long session doesn't use it up.
    public mutating func planForAfterwards(_ offer: Offer?, from end: Date) {
        today.planForAfterwards(offer, from: end)
        deletedPlan = nil
    }

    /// - Returns: What was finished, or `nil` if nothing was under way.
    @discardableResult
    public mutating func finish(at now: Date, calendar: Calendar) -> Offer? {
        guard let offer = today.plan(at: now)?.offer else { return nil }
        switch offer {
        case .idea: today.finish(at: now, calendar: calendar)
        case .toDo(let id, _): check(id, at: now)
        }
        return offer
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

    public mutating func check(_ id: ToDo.ID, at now: Date) {
        changeToDos { $0.check(id, at: now) }
    }

    public mutating func uncheck(_ id: ToDo.ID) {
        changeToDos { $0.uncheck(id) }
    }

    public mutating func changeToDos(_ change: (inout ToDoList) -> Void) {
        change(&toDos)
        today.follow(toDos, deleted: &deletedPlan)
    }

    public mutating func changeToday(_ change: (inout TodayState) -> Void) {
        change(&today)
        today.follow(toDos, deleted: &deletedPlan)
    }
}
