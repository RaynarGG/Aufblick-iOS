import Foundation

/// What the Today screen knows about the current day: energy, what's done and what the user is doing.
///
/// Shared through the app group, so the shield shows the same idea the app opens with.
public struct TodayState: Codable, Equatable, Sendable {
    /// What the user is doing right now.
    public struct Plan: Equatable, Sendable {
        public fileprivate(set) var offer: Offer
        public let startedAt: Date
    }

    /// How many ideas are offered at a time. More would turn the offer into a list to work through.
    public static let ideaCount = 3
    private static let planLifetime: TimeInterval = 3 * 60 * 60

    /// The day that `storedEnergy` and `storedDone` belong to.
    private var day: DayKey?
    private var storedEnergy: Energy?
    private var storedDone: [IdeaID] = []
    private var storedPlan: Plan?
    /// Ideas the user moved on from, the most recent one last.
    private var storedSeen: [IdeaID] = []
    /// The first open to-do, copied from the list for the shield. Optional like everything added after
    /// the first version, or older data couldn't be read any more.
    private var storedToDo: Offer?

    public init() {}

    public func energy(at now: Date, calendar: Calendar) -> Energy? {
        day == DayKey(now, calendar: calendar) ? storedEnergy : nil
    }

    public func done(at now: Date, calendar: Calendar) -> [IdeaID] {
        day == DayKey(now, calendar: calendar) ? storedDone : []
    }

    public func plan(at now: Date) -> Plan? {
        guard let storedPlan, now < storedPlan.startedAt.addingTimeInterval(Self.planLifetime) else { return nil }
        return storedPlan
    }

    /// What Today opens with: the first to-do of the user, or else the first idea. The shield names the same.
    public func first(at now: Date, calendar: Calendar) -> Offer? {
        storedToDo ?? ideas(at: now, calendar: calendar).first.map { .idea($0.id) }
    }

    /// The current ideas. The order is random but fixed for a part of the day. Nothing repeats until
    /// everything that fits had its turn.
    public func ideas(at now: Date, calendar: Calendar) -> [Idea] {
        Array(openIdeas(at: now, calendar: calendar).prefix(Self.ideaCount))
    }

    public func hasOtherIdeas(at now: Date, calendar: Calendar) -> Bool {
        openIdeas(at: now, calendar: calendar).count > Self.ideaCount
    }

    private func openIdeas(at now: Date, calendar: Calendar) -> [Idea] {
        let hour = calendar.component(.hour, from: now)
        var generator = SeededGenerator("\(DayKey(now, calendar: calendar).value) \(DayTime(hour: hour))")
        var taken = Set(done(at: now, calendar: calendar))
        if case .idea(let idea) = plan(at: now)?.offer { taken.insert(idea) }
        let open = IdeaCatalog.fitting(hour: hour, energy: energy(at: now, calendar: calendar))
            .shuffled(using: &generator)
            .filter { !taken.contains($0.id) }
        // New ones first, then the ones that were offered the longest time ago.
        return open.filter { !storedSeen.contains($0.id) }
            + storedSeen.compactMap { seen in open.first { $0.id == seen } }
    }

    public mutating func setEnergy(_ energy: Energy, at now: Date, calendar: Calendar) {
        beginDay(at: now, calendar: calendar)
        storedEnergy = energy
    }

    public mutating func showOtherIdeas(at now: Date, calendar: Calendar) {
        // While the user is doing something, the offer isn't on screen.
        guard plan(at: now) == nil else { return }
        let offered = ideas(at: now, calendar: calendar).map(\.id)
        storedSeen.removeAll(where: offered.contains)
        storedSeen += offered
    }

    mutating func start(_ offer: Offer, at now: Date) {
        storedPlan = Plan(offer: offer, startedAt: now)
    }

    /// Finishes the planned idea. A planned to-do is finished by checking it off in the list.
    mutating func finish(at now: Date, calendar: Calendar) {
        guard case .idea(let idea) = plan(at: now)?.offer else { return }
        beginDay(at: now, calendar: calendar)
        storedDone.append(idea)
        storedPlan = nil
    }

    public mutating func cancel() {
        storedPlan = nil
    }

    /// Keeps the copies of the user's to-dos up to date. A planned to-do that is done or deleted ends the plan.
    mutating func follow(_ list: ToDoList) {
        storedToDo = list.open.first.map(Offer.init)
        guard case .toDo(let id, _) = storedPlan?.offer else { return }
        if let toDo = list.open.first(where: { $0.id == id }) {
            storedPlan?.offer = Offer(toDo)
        } else {
            storedPlan = nil
        }
    }

    private mutating func beginDay(at now: Date, calendar: Calendar) {
        let today = DayKey(now, calendar: calendar)
        guard day != today else { return }
        day = today
        storedEnergy = nil
        storedDone = []
    }
}

/// Stored flat, because the first version wrote `{"idea": "drinkWater", "startedAt": 0}`.
extension TodayState.Plan: Codable {
    private enum CodingKeys: CodingKey { case startedAt }

    public init(from decoder: Decoder) throws {
        offer = try Offer(from: decoder)
        startedAt = try decoder.container(keyedBy: CodingKeys.self).decode(Date.self, forKey: .startedAt)
    }

    public func encode(to encoder: Encoder) throws {
        try offer.encode(to: encoder)
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(startedAt, forKey: .startedAt)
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
