import Foundation

/// What the Today screen knows about the current day: energy, what's done and what the user is doing. And what lasts
/// longer than a day: which ideas the user likes to see, and which not.
///
/// Shared through the app group, so the shield shows the same idea the app opens with.
public struct TodayState: Codable, Equatable, Sendable {
    /// What the user is doing right now, or wants to do once the session is over.
    public struct Plan: Equatable, Sendable {
        public enum Phase: Equatable, Sendable {
            /// The session is still running.
            case later
            /// The session is over, but the first step is up to the user: a countdown to start or a list to open.
            case ready
            case underWay
        }

        public fileprivate(set) var offer: Offer
        /// For a plan made on the way into the apps, this is the end of the session.
        public let startedAt: Date
        /// When the user first decided on it. Sessions and reminders in between move `startedAt`, but not this.
        let chosenAt: Date
        /// Whether it was made on the way into the apps and the user hasn't begun yet.
        fileprivate var isForAfterwards = false

        /// The user began it, and it wasn't only planned on the way into the apps.
        var hasBegun: Bool { !isForAfterwards }

        public func phase(at now: Date) -> Phase {
            guard isForAfterwards else { return .underWay }
            if now < startedAt { return .later }
            guard case .idea(let idea) = offer else { return .underWay }
            return idea.opensToDos || IdeaCatalog.idea(idea)?.minutes != nil ? .ready : .underWay
        }

        /// With a clock that was set back, "afterwards" would never come.
        fileprivate func isTooFarAhead(at now: Date) -> Bool {
            let longestSession = Double(SessionRules.choices.max() ?? 0) * 60
            return isForAfterwards && startedAt.timeIntervalSince(now) > longestSession + 60
        }
    }

    /// A habit that can be on offer, copied from the list, because the shield can't read that.
    private struct HabitInLine: Codable, Equatable, Sendable {
        let habit: Offer
        let weekdays: Set<Int>
        /// Only the days that can still matter.
        var done: Set<DayKey>

        func isOpen(on day: DayKey) -> Bool {
            day.weekday.map { weekdays.contains($0.rawValue) } == true && !done.contains(day)
        }
    }

    /// How many ideas are offered at a time, or one less next to a habit. More would turn the offer into a list to work through.
    public static let ideaCount = 3
    private static let planLifetime: TimeInterval = 3 * 60 * 60

    // Ideas and interests are stored by name. So a name that only a later version knows stays where it is, and someone who
    // went back to this one finds everything again after the next update.

    /// The day that `storedEnergy` and `storedDone` belong to.
    private var day: DayKey?
    private var storedEnergy: Energy?
    private var storedDone: [String] = []
    private var storedPlan: Plan?
    /// Ideas the user moved on from, the most recent one last.
    private var storedSeen: [String] = []
    /// The same for those that were on top, because the shield only names that one.
    private var storedOnTop: [String] = []
    /// The first open to-do, copied from the list, because the shield can't read that. No other one gets here.
    private var storedToDo: Offer?
    /// The habits whose turn it can be before someone opens Aufblick again, in their order: the next one for today, and the first
    /// one for every weekday. Without those, the shield would name an idea every morning until Aufblick was opened.
    private var storedHabits: [HabitInLine]?
    /// Habits that were on offer already, the most recent one last.
    private var storedSeenHabits: [Habit.ID]?
    private var storedInterests: Set<String>?
    private var storedHidden: [String]?

    public init() {}

    public func energy(at now: Date, calendar: Calendar) -> Energy? {
        day == DayKey(now, calendar: calendar) ? storedEnergy : nil
    }

    public func done(at now: Date, calendar: Calendar) -> [IdeaID] {
        day == DayKey(now, calendar: calendar) ? storedDone.compactMap(IdeaID.init(rawValue:)) : []
    }

    public func plan(at now: Date) -> Plan? {
        guard let storedPlan, now < storedPlan.startedAt.addingTimeInterval(Self.planLifetime),
              !storedPlan.isTooFarAhead(at: now) else { return nil }
        return storedPlan
    }

    /// The only to-do that Today shows and the shield can name: the first open one.
    public var firstToDo: Offer? { storedToDo }

    /// The only habit on offer: the next one that is meant for today and still open. It takes the first of the three rows.
    public func habit(at now: Date, calendar: Calendar) -> Offer? {
        let today = DayKey(now, calendar: calendar)
        return storedHabits?.first { $0.isOpen(on: today) }?.habit
    }

    /// The one row that is open on Today and carries the main button: what the user tapped, or else the first to-do, the habit
    /// or the first idea.
    public func openOffer(selected: Offer.ID?, at now: Date, calendar: Calendar) -> Offer? {
        let offers = [storedToDo, habit(at: now, calendar: calendar)].compactMap(\.self) + ideas(at: now, calendar: calendar).map { .idea($0.id) }
        return offers.first { $0.id == selected } ?? offers.first
    }

    /// The one thing the shield names, which is what Today opens with: the plan, or else the first to-do, the habit or the
    /// first idea.
    public func offerOnShield(at now: Date, calendar: Calendar) -> Offer? {
        plan(at: now)?.offer ?? openOffer(selected: nil, at: now, calendar: calendar)
    }

    /// The current ideas. The order is random but fixed for a part of the day.
    ///
    /// Ideas about the user's interests come first, in all rows but one. Whoever is next in line among the others gets the
    /// rest, so everything has its turn. What was on offer last rests, as long as there's enough else.
    ///
    /// Every trip to the background is a new visit. So one idea about the interests always stays for the next one: with
    /// two that fit, they take turns instead of coming together and then both being gone.
    public func ideas(at now: Date, calendar: Calendar) -> [Idea] {
        let count = ideaCount(at: now, calendar: calendar)
        let line = openIdeas(at: now, calendar: calendar)
        let last = storedSeen.suffix(Self.ideaCount)
        let matching = line.filter(isAboutInterests)
        let rested = line.filter { !last.contains($0.id.rawValue) }
        let share = min(count - 1, max(1, matching.count - 1))
        let about = rested.filter(isAboutInterests), others = rested.filter { !isAboutInterests($0) }
        let first = longestNotOnTop(about).prefix(share)
        let rest = first.isEmpty && matching.count < 2 ? withNextOnTop(others) : others
        var offered = Array((first + rest).prefix(count))
        // Too little for three: whoever waited longest, even if it was there a moment ago.
        offered += (offered.isEmpty ? withNextOnTop(line) : line).filter { !offered.contains($0) }
            .prefix(count - offered.count)
        // Without this, someone could find none of them, for example when only what was there last fits at another time.
        if matching.count > 1, !offered.contains(where: isAboutInterests) { offered[offered.count - 1] = matching[0] }
        return offered
    }

    /// The shield only names the one on top. In line alone, some ideas would always come up together with the same others,
    /// and always below them. So whoever has never been on top goes first, or was there the longest time ago.
    private func longestNotOnTop(_ ideas: [Idea]) -> [Idea] { ideas.sorted { turnOnTop($0) < turnOnTop($1) } }

    /// The same for the first one only. The others stay in line, so that everything is on offer equally often.
    private func withNextOnTop(_ ideas: [Idea]) -> [Idea] {
        guard let next = ideas.min(by: { turnOnTop($0) < turnOnTop($1) }) else { return [] }
        return [next] + ideas.filter { $0 != next }
    }

    private func ideaCount(at now: Date, calendar: Calendar) -> Int {
        Self.ideaCount - (habit(at: now, calendar: calendar) == nil ? 0 : 1)
    }

    private func turnOnTop(_ idea: Idea) -> Int { storedOnTop.firstIndex(of: idea.id.rawValue) ?? -1 }

    private func isAboutInterests(_ idea: Idea) -> Bool { idea.interest.map(interests.contains) == true }

    public func hasOtherIdeas(at now: Date, calendar: Calendar) -> Bool {
        openIdeas(at: now, calendar: calendar).count > ideaCount(at: now, calendar: calendar)
    }

    /// Whether there are ideas besides the one thing the shield names.
    public func hasIdeasBeyondFirst(at now: Date, calendar: Calendar) -> Bool {
        let named = offerOnShield(at: now, calendar: calendar)
        return ideas(at: now, calendar: calendar).contains { .idea($0.id) != named }
    }

    /// Whether something would be on offer now if the user hadn't hidden it.
    public func hidesFittingIdeas(at now: Date, calendar: Calendar) -> Bool {
        var all = self
        all.storedHidden = nil
        return all.openIdeas(at: now, calendar: calendar).count > openIdeas(at: now, calendar: calendar).count
    }

    /// Everything that can be on offer now, in the order of its turn.
    private func openIdeas(at now: Date, calendar: Calendar) -> [Idea] {
        let hour = calendar.component(.hour, from: now)
        var generator = SeededGenerator("\(DayKey(now, calendar: calendar).value) \(DayTime(hour: hour))")
        var taken = Set(done(at: now, calendar: calendar) + hidden)
        if case .idea(let idea) = plan(at: now)?.offer { taken.insert(idea) }
        let open = IdeaCatalog.fitting(hour: hour, energy: energy(at: now, calendar: calendar))
            .shuffled(using: &generator)
            .filter { !taken.contains($0.id) }
        // New ones first, then the ones that were offered the longest time ago.
        return open.filter { !storedSeen.contains($0.id.rawValue) }
            + storedSeen.compactMap { seen in open.first { $0.id.rawValue == seen } }
    }

    public mutating func setEnergy(_ energy: Energy, at now: Date, calendar: Calendar) {
        beginDay(at: now, calendar: calendar)
        storedEnergy = energy
    }

    public mutating func showOtherIdeas(at now: Date, calendar: Calendar) {
        // While the user is doing something, the offer isn't on screen.
        guard plan(at: now) == nil else { return }
        let offered = ideas(at: now, calendar: calendar).map(\.id.rawValue)
        storedSeen = storedSeen.filter { !offered.contains($0) } + offered
        storedOnTop = storedOnTop.filter { $0 != offered.first } + offered.prefix(1)
    }

    /// The visit is over. The next one brings other ideas and the next habit.
    mutating func leave(_ habits: HabitList, at now: Date, calendar: Calendar) {
        guard plan(at: now) == nil else { return }
        let offered = habit(at: now, calendar: calendar)
        showOtherIdeas(at: now, calendar: calendar)
        guard case .habit(let id, _) = offered else { return }
        storedSeenHabits = (storedSeenHabits ?? []).filter { $0 != id } + [id]
        lineUp(habits, at: now, calendar: calendar)
    }

    // MARK: What the user likes

    public var interests: Set<Interest> { Set((storedInterests ?? []).compactMap(Interest.init(rawValue:))) }

    /// Chooses an interest or takes it back.
    public mutating func toggle(_ interest: Interest) {
        var names = storedInterests ?? []
        if names.remove(interest.rawValue) == nil {
            names.insert(interest.rawValue)
            // Whoever chooses something wants to see it now, even if it was on offer a moment ago.
            storedSeen.removeAll { name in IdeaID(rawValue: name).flatMap(IdeaCatalog.idea)?.interest == interest }
        }
        storedInterests = names.isEmpty ? nil : names
    }

    /// Ideas that aren't for the user, the most recent one last.
    public var hidden: [IdeaID] { (storedHidden ?? []).compactMap(IdeaID.init(rawValue:)) }

    public mutating func hide(_ idea: IdeaID) {
        guard !hidden.contains(idea) else { return }
        storedHidden = (storedHidden ?? []) + [idea.rawValue]
        // Nobody sets out to do what isn't for them.
        if storedPlan?.offer == .idea(idea) { storedPlan = nil }
    }

    /// Puts it back where it was in line, so undoing right away brings back the same three ideas.
    public mutating func showAgain(_ idea: IdeaID) {
        let left = (storedHidden ?? []).filter { $0 != idea.rawValue }
        storedHidden = left.isEmpty ? nil : left
    }

    // MARK: Doing something

    mutating func start(_ offer: Offer, at now: Date) {
        storedPlan = Plan(offer: offer, startedAt: now, chosenAt: chosenAt(offer, at: now))
    }

    /// What the user chose on the way into the apps. `nil` is an answer too: nothing goes on behind the session.
    mutating func planForAfterwards(_ offer: Offer?, from end: Date, at now: Date) {
        storedPlan = offer.map { Plan(offer: $0, startedAt: end, chosenAt: chosenAt($0, at: now), isForAfterwards: true) }
    }

    /// Whoever takes along what is planned already decided on it back then.
    private func chosenAt(_ offer: Offer, at now: Date) -> Date {
        guard let plan = plan(at: now), plan.offer.id == offer.id else { return now }
        return plan.chosenAt
    }

    /// The apps closed before the planned end, so nothing has to be waited for any more.
    mutating func bringPlanForward(at now: Date) {
        guard let plan = plan(at: now), plan.phase(at: now) == .later else { return }
        planForAfterwards(plan.offer, from: now, at: now)
    }

    /// Finishes the planned idea. A planned to-do or habit is finished by checking it off in its list.
    mutating func finish(at now: Date, calendar: Calendar) {
        guard case .idea(let idea) = plan(at: now)?.offer else { return }
        beginDay(at: now, calendar: calendar)
        storedDone.append(idea.rawValue)
        storedPlan = nil
    }

    public mutating func cancel() {
        storedPlan = nil
    }

    /// Keeps the first to-do and a planned to-do or habit up to date. Once that is done or deleted, the plan ends. As long as a
    /// list can't be read, nobody knows whether they are, so they stay as they were stored.
    ///
    /// - Parameter deleted: The plan whose to-do or habit was deleted. It comes back together with it, unless the user chose
    ///   something else since then.
    mutating func follow(_ list: ToDoList, _ habits: HabitList, deleted: inout Plan?) {
        if case .toDo(let id, _) = storedToDo, list.couldStillAppear(id) {
            // It stands above everything that was written meanwhile.
        } else {
            storedToDo = list.open.first.map(Offer.init)
        }
        let wasDeleted = storedPlan == nil
        storedPlan = storedPlan ?? deleted
        deleted = nil
        let current: Offer?, couldStillAppear: Bool, canComeBack: Bool
        switch storedPlan?.offer {
        case nil, .idea: return
        case .toDo(let id, _):
            current = list.open.first { $0.id == id }.map(Offer.init)
            (couldStillAppear, canComeBack) = (list.couldStillAppear(id), list.canBringBack(id))
        case .habit(let id, _):
            current = habits[id].map(Offer.init)
            (couldStillAppear, canComeBack) = (habits.couldStillAppear(id), habits.canBringBack(id))
        }
        if let current {
            storedPlan?.offer = current
        } else if wasDeleted || !couldStillAppear {
            if canComeBack { deleted = storedPlan }
            storedPlan = nil
        }
    }

    /// Copies the habits whose turn it can be. All others stay in their list.
    mutating func lineUp(_ habits: HabitList, at now: Date, calendar: Calendar) {
        let today = DayKey(now, calendar: calendar)
        // Flying west brings yesterday back.
        func recent(_ days: Set<DayKey>) -> Set<DayKey> {
            days.filter { ($0.number ?? 0) >= (today.number ?? 0) - 1 }
        }
        // What can't be read yet stands above everything that was written meanwhile.
        var line = (storedHabits ?? []).filter {
            guard case .habit(let id, _) = $0.habit else { return false }
            return habits.couldStillAppear(id)
        }
        for index in line.indices {
            guard case .habit(let id, _) = line[index].habit else { continue }
            line[index].done.formUnion(habits.doneUnread(id))
        }
        line += habits.items.map {
            HabitInLine(habit: Offer($0), weekdays: Set($0.weekdays.map(\.rawValue)), done: recent($0.done))
        }
        // New ones first, then the one that was on offer the longest time ago.
        let seen = (storedSeenHabits ?? []).filter { id in line.contains { $0.habit.id == .habit(id) } }
        line = line.filter { one in !seen.contains { one.habit.id == .habit($0) } }
            + seen.compactMap { id in line.first { $0.habit.id == .habit(id) } }

        var kept = Set(Weekday.allCases.compactMap { day in line.first { $0.weekdays.contains(day.rawValue) }?.habit.id })
        if let next = line.first(where: { $0.isOpen(on: today) }) { kept.insert(next.habit.id) }
        line = line.filter { kept.contains($0.habit.id) }
        storedHabits = line.isEmpty ? nil : line
        storedSeenHabits = seen.isEmpty ? nil : seen
    }

    private mutating func beginDay(at now: Date, calendar: Calendar) {
        let today = DayKey(now, calendar: calendar)
        guard day != today else { return }
        day = today
        storedEnergy = nil
        storedDone = []
    }
}

extension TodayState {
    /// Every field for itself: one that is missing or that only a later version understands, like a plan with an unknown
    /// idea, must not take all the others along. A new field belongs here too.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func read<Field: Decodable>(_ key: CodingKeys) -> Field? { try? values.decodeIfPresent(Field.self, forKey: key) }
        day = read(.day)
        storedEnergy = read(.storedEnergy)
        storedDone = read(.storedDone) ?? []
        storedPlan = read(.storedPlan)
        storedSeen = read(.storedSeen) ?? []
        storedOnTop = read(.storedOnTop) ?? []
        storedToDo = read(.storedToDo)
        storedHabits = read(.storedHabits)
        storedSeenHabits = read(.storedSeenHabits)
        storedInterests = read(.storedInterests)
        storedHidden = read(.storedHidden)
    }
}

/// Stored flat, because the first version wrote `{"idea": "drinkWater", "startedAt": 0}`.
extension TodayState.Plan: Codable {
    private enum CodingKeys: CodingKey { case startedAt, chosenAt, isForAfterwards }

    public init(from decoder: Decoder) throws {
        offer = try Offer(from: decoder)
        let values = try decoder.container(keyedBy: CodingKeys.self)
        startedAt = try values.decode(Date.self, forKey: .startedAt)
        // Versions up to 1.1.0 didn't have it.
        chosenAt = (try? values.decodeIfPresent(Date.self, forKey: .chosenAt)) ?? startedAt
        // Versions up to 0.6.0 didn't have it: every plan had begun.
        isForAfterwards = (try? values.decodeIfPresent(Bool.self, forKey: .isForAfterwards)) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        try offer.encode(to: encoder)
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(startedAt, forKey: .startedAt)
        if chosenAt != startedAt { try values.encode(chosenAt, forKey: .chosenAt) }
        if isForAfterwards { try values.encode(true, forKey: .isForAfterwards) }
    }
}

/// SplitMix64. Unlike the system's generator it gives every process the same order for the same seed.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(_ seed: String) {
        // FNV-1a, because `Hasher` gives different results in every process.
        state = seed.utf8.reduce(0xCBF2_9CE4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 }
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
