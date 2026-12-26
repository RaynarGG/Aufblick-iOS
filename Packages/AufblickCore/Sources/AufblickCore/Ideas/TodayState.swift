import Foundation

/// What the Today screen knows about the current day: energy, what's done and what the user is doing.
///
/// Shared through the app group, so the shield shows the same idea the app opens with.
public struct TodayState: Codable, Equatable, Sendable {
    /// An idea the user is doing right now.
    public struct Plan: Codable, Equatable, Sendable {
        public let idea: IdeaID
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

    /// The current offer. The order is random but fixed for a part of the day. Nothing repeats until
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
        let taken = Set(done(at: now, calendar: calendar) + [plan(at: now)?.idea].compactMap(\.self))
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

    public mutating func start(_ idea: IdeaID, at now: Date) {
        storedPlan = Plan(idea: idea, startedAt: now)
    }

    public mutating func finish(at now: Date, calendar: Calendar) {
        guard let plan = plan(at: now) else { return }
        beginDay(at: now, calendar: calendar)
        storedDone.append(plan.idea)
        storedPlan = nil
    }

    public mutating func cancel() {
        storedPlan = nil
    }

    private mutating func beginDay(at now: Date, calendar: Calendar) {
        let today = DayKey(now, calendar: calendar)
        guard day != today else { return }
        day = today
        storedEnergy = nil
        storedDone = []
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
