import Foundation
import Testing
@testable import AufblickCore

private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, day: Int = 10) -> Date {
    berlin.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
}

private func state(_ interests: Set<Interest> = [], hidden: [IdeaID] = [], energy: Energy? = nil, at now: Date = at(14)) -> TodayState {
    var today = TodayState()
    for interest in Interest.allCases where interests.contains(interest) { today.toggle(interest) }
    for idea in hidden { today.hide(idea) }
    if let energy { today.setEnergy(energy, at: now, calendar: berlin) }
    return today
}

private extension TodayState {
    func ideas(at now: Date = at(14)) -> [IdeaID] { ideas(at: now, calendar: berlin).map(\.id) }
    mutating func moveOn(at now: Date = at(14)) { showOtherIdeas(at: now, calendar: berlin) }
}

private func ideas(of interests: Set<Interest>) -> Set<IdeaID> {
    Set(IdeaCatalog.all.filter { $0.interest.map(interests.contains) == true }.map(\.id))
}

private func fitting(_ hour: Int, _ energy: Energy? = nil) -> Set<IdeaID> {
    Set(IdeaCatalog.fitting(hour: hour, energy: energy).map(\.id))
}

@Suite struct InterestsOfIdeasTests {
    /// From Android's catalog, plus general ideas that obviously belong to an interest as well.
    @Test func everyInterestHasIdeas() {
        #expect(ideas(of: [.sport]) == [.workOut, .run, .pushUps, .stretch, .balance])
        #expect(ideas(of: [.music]) == [.practiceMusic, .newMusic, .hum])
        #expect(ideas(of: [.reading]) == [.readPages, .readingNote, .randomPage, .childhoodStory])
        #expect(ideas(of: [.nature]) == [.timeOutdoors, .photoOutside, .freshAir, .lookFar, .listenOutside])
        #expect(ideas(of: [.technology]) == [.techTutorial, .personalProject, .deleteApp, .howItWorks])
        #expect(ideas(of: [.cooking]) == [.cookSomethingNew, .cookAbroad, .smellSpices, .inventPizza])
        #expect(ideas(of: [.art]) == [.createSomething, .sketch, .shadesOfBlue, .palmDrawing])
        #expect(ideas(of: [.social]) == [.sendMessage, .callSomeone, .makePlans, .getTogether, .groupActivity])
        #expect(ideas(of: [.household]) == [.tidyUp, .laundry, .dishes, .cleanSurface, .trash, .declutter])
    }

    /// Whoever is tired is the one who reaches for the phone. What they like must not be out of reach just then, at no
    /// hour of the day.
    @Test(arguments: Interest.allCases) func aTiredPersonFindsSomethingToo(interest: Interest) {
        for hour in 0..<24 {
            let matching = fitting(hour, .low).intersection(ideas(of: [interest]))
            switch (interest, hour) {
            // Nobody wants a message at night or before the day has begun.
            case (.social, 20...), (.social, ..<9): #expect(matching.isEmpty, "\(hour):00")
            // Chores need light and make noise. The machine and the dishes can wait until the morning.
            case (.household, 20...), (.household, ..<7): #expect(matching.isEmpty, "\(hour):00")
            default: #expect(!matching.isEmpty, "\(hour):00")
            }
        }
    }

    /// Someone who lies awake, or next to somebody who sleeps. None of these needs light, makes noise or leads outside.
    @Test(arguments: [23, 0, 3, 6]) func withLittleEnergyTheNightStaysQuiet(hour: Int) {
        #expect(fitting(hour, .low) == [
            .slowBreaths, .goToSleep, .phoneAway, .proudOf,
            .stretch, .hum, .childhoodStory, .listenOutside, .howItWorks, .inventPizza, .palmDrawing,
        ])
    }
}

@Suite struct ChosenInterestsTests {
    @Test func nobodyHasToChooseAny() {
        #expect(TodayState().interests.isEmpty)
        #expect(state([.sport, .music]).interests == [.sport, .music])
    }

    @Test func aSecondTapTakesItBack() {
        var today = state([.sport, .music])
        today.toggle(.sport)
        #expect(today.interests == [.music])
        today.toggle(.music)
        #expect(today == TodayState())
    }

    /// Up to two rows for the interests. But one of their ideas stays for the next visit, or there would be none then.
    @Test(arguments: Interest.allCases) func theirIdeasComeFirst(interest: Interest) {
        for hour in 0..<24 {
            for energy in [nil] + Energy.allCases {
                let now = at(hour)
                let offered = state([interest], energy: energy, at: now).ideas(at: now)
                let matching = fitting(hour, energy).intersection(ideas(of: [interest]))
                #expect(matching.isSuperset(of: offered.prefix(rows(for: matching))), "\(hour):00, \(offered)")
                #expect(offered.count == min(3, fitting(hour, energy).count))
            }
        }
    }

    /// Otherwise someone chooses "Sports" and sees nothing of it, because both ideas were on offer this morning.
    @Test func aNewChoiceShowsAtOnce() {
        var before = TodayState()
        for _ in 0..<12 {
            for interest in Interest.allCases {
                var today = before
                today.toggle(interest)
                let matching = ideas(of: [interest]).intersection(fitting(14))
                #expect(matching.isSuperset(of: today.ideas().prefix(rows(for: matching))), "\(interest)")
            }
            before.moveOn()
        }
    }

    private func rows(for matching: Set<IdeaID>) -> Int { min(2, matching.count, max(1, matching.count - 1)) }
}

/// Every trip to the background is a visit. This is what someone sees who comes back again and again.
@Suite struct ManyVisitsTests {
    private struct Moment { let hour: Int, energy: Energy? }

    /// One for everything that can fit, because many hours have the same ideas.
    private static let moments: [Moment] = {
        var known: Set<Set<IdeaID>> = []
        return (0..<24).flatMap { hour in Energy.allCases.map { Moment(hour: hour, energy: $0) } }
            .filter { known.insert(fitting($0.hour, $0.energy)).inserted }
    }()

    private func visits(_ interests: Set<Interest>, _ moment: Moment, count: Int = 30) -> [Set<IdeaID>] {
        let now = at(moment.hour)
        var today = state(interests, energy: moment.energy, at: now)
        return (0..<count).map { _ in
            defer { today.moveOn(at: now) }
            return Set(today.ideas(at: now))
        }
    }

    /// "Ideas about your interests come first" is a promise. A single one may take turns with others.
    @Test(arguments: Interest.allCases) func alwaysAnIdeaAboutTheInterest(interest: Interest) {
        for moment in Self.moments {
            let matching = ideas(of: [interest]).intersection(fitting(moment.hour, moment.energy))
            let without = visits([interest], moment).map { $0.isDisjoint(with: matching) }
            switch matching.count {
            case 0: break
            case 1: #expect(!zip(without, without.dropFirst()).contains { $0 && $1 }, "\(moment)")
            default: #expect(!without.contains(true), "\(moment): \(without.count { $0 }) visits without")
            }
        }
    }

    /// Choosing an interest must never lead to less of it, neither in fewer visits nor in fewer rows.
    @Test func neverLessThanWithoutChoosing() {
        for moment in Self.moments {
            let without = visits([], moment)
            for interest in Interest.allCases {
                let matching = ideas(of: [interest]).intersection(fitting(moment.hour, moment.energy))
                let chosen = visits([interest], moment).map { $0.intersection(matching).count }
                let not = without.map { $0.intersection(matching).count }
                #expect(chosen.count { $0 > 0 } >= not.count { $0 > 0 }, "\(interest), \(moment)")
                #expect(chosen.reduce(0, +) >= not.reduce(0, +), "\(interest), \(moment)")
            }
        }
    }

    /// Six are enough for two visits, and the others always have a row too: all of them get their turn.
    @Test(arguments: Interest.allCases) func nothingTwiceInARow(interest: Interest) {
        for moment in Self.moments {
            let fitting = fitting(moment.hour, moment.energy)
            // Whoever isn't about the interest shares one row per visit, so this is the longest that anything can take.
            let visits = visits([interest], moment, count: max(30, fitting.count))
            #expect(visits.reduce(Set()) { $0.union($1) } == fitting, "\(moment)")
            guard fitting.count >= 6 else { continue }
            #expect(zip(visits, visits.dropFirst()).allSatisfy { $0.isDisjoint(with: $1) }, "\(moment)")
            #expect(visits.allSatisfy { !$0.isSubset(of: ideas(of: [interest])) }, "\(moment)")
        }
    }

    /// More often than the others, or the choice would mean nothing.
    @Test(arguments: Interest.allCases) func theyComeUpMoreOften(interest: Interest) {
        var count: [IdeaID: Int] = [:]
        for idea in visits([interest], Moment(hour: 14, energy: nil)).joined() { count[idea, default: 0] += 1 }
        let matching = ideas(of: [interest]).intersection(fitting(14))
        let others = fitting(14).subtracting(matching)
        let most = others.map { count[$0, default: 0] }.max() ?? 0
        for idea in matching { #expect(count[idea, default: 0] >= 2 * most, "\(idea): \(count)") }
    }

    /// The shield only names the first one. So it must not always be the same few, while the others only ever stand below
    /// them.
    @Test func everyIdeaIsOnTopAtSomePoint() {
        for moment in Self.moments {
            let fitting = fitting(moment.hour, moment.energy), now = at(moment.hour)
            for interests in [[]] + Interest.allCases.map({ [$0] }) as [Set<Interest>] {
                var today = state(interests, energy: moment.energy, at: now), onTop: Set<IdeaID> = []
                for _ in 0..<2 * fitting.count {
                    today.ideas(at: now).first.map { _ = onTop.insert($0) }
                    today.moveOn(at: now)
                }
                let matching = fitting.intersection(ideas(of: interests))
                // From two on, those about the interests are always on top.
                let expected = interests.isEmpty ? fitting : matching
                #expect(onTop.isSuperset(of: expected), "\(interests), \(moment)")
            }
        }
    }

    /// Few ideas fit late in the evening with little energy, and fewer for someone who has hidden some. The visits during
    /// the day must not bring back the same order every evening.
    @Test(arguments: [[], [9, 13, 18]]) func anotherOneOnTopEveryEvening(visitsByDay: [Int]) {
        for (hour, hidden) in [(20, []), (22, [.phoneAway]), (22, []), (22, [.phoneAway, .goToSleep])] as [(Int, [IdeaID])] {
            var today = state(hidden: hidden)
            var onTop: [IdeaID?] = []
            // Up to 14 ideas share the evenings, and during the day others are on top as well.
            for day in 1...56 {
                for hour in visitsByDay { today.moveOn(at: at(hour, day: day)) }
                let now = at(hour, day: day)
                today.setEnergy(.low, at: now, calendar: berlin)
                onTop.append(today.ideas(at: now).first)
                today.moveOn(at: now)
            }
            let left = fitting(hour, .low).subtracting(hidden)
            #expect(Set(onTop) == Set(left.map { $0 as IdeaID? }), "\(hour):00")
            #expect(!zip(onTop, onTop.dropFirst()).contains { $0 == $1 }, "\(hour):00: \(onTop)")
        }
    }
}

@Suite struct NotForMeTests {
    @Test func aHiddenIdeaIsGoneForGood() {
        let hidden = TodayState().ideas()[0]
        var today = state(hidden: [hidden])
        #expect(today.hidden == [hidden])
        for day in 10..<13 {
            for _ in 0..<20 {
                #expect(!today.ideas(at: at(14, day: day)).contains(hidden))
                today.moveOn(at: at(14, day: day))
            }
        }
    }

    /// Whoever hides one is still looking at the other two. The open row, which is what the shield names, stays the same
    /// unless that's the one.
    @Test(arguments: [[], Set(Interest.allCases)] + Interest.allCases.map { [$0] } as [Set<Interest>])
    func theOthersStay(interests: Set<Interest>) {
        var today = state(interests)
        var random = SplitMix(state: 1)
        // Every hour and every mood leaves another line behind.
        for day in 1...100 {
            for hour in [Int.random(in: 0..<12, using: &random), Int.random(in: 12..<24, using: &random)] {
                let now = at(hour, day: day)
                today.setEnergy(Energy.allCases.randomElement(using: &random)!, at: now, calendar: berlin)
                let before = today.ideas(at: now)
                let matching = ideas(of: interests).intersection(fitting(hour, today.energy(at: now, calendar: berlin)))
                for idea in before {
                    var next = today
                    next.hide(idea)
                    let left = next.ideas(at: now)
                    #expect(Set(left).isSuperset(of: Set(before).subtracting([idea])), "\(before) without \(idea): \(left)")
                    #expect(left.count == 3)
                    // With a single one left, its row is shared from then on, and the others may swap.
                    if matching.count == 2, matching.contains(idea) { continue }
                    #expect(idea == before[0] || left[0] == before[0], "\(before) without \(idea): \(left)")
                }
                today.moveOn(at: now)
            }
        }
    }

    @Test func undoingBringsBackTheSameScreen() {
        var today = state([.sport, .household])
        today.moveOn()
        let before = today
        for idea in today.ideas() { today.hide(idea) }
        #expect(Set(today.ideas()).isDisjoint(with: before.ideas()))
        for idea in before.ideas().reversed() { today.showAgain(idea) }
        #expect(today == before)
    }

    @Test func hidingTwiceIsHidingOnce() {
        var today = state(hidden: [.run, .dishes, .run])
        #expect(today.hidden == [.run, .dishes])
        today.showAgain(.sketch)
        today.showAgain(.run)
        #expect(today.hidden == [.dishes])
    }

    /// Or the shield would go on saying "You set out to".
    @Test func hidingWhatIsUnderWayEndsIt() {
        var today = TodayState()
        today.start(.idea(.dishes), at: at(14))
        today.hide(.run)
        #expect(today.plan(at: at(14))?.offer == .idea(.dishes))
        today.hide(.dishes)
        #expect(today.plan(at: at(14)) == nil)
        let named = today.offerOnShield(at: at(14), calendar: berlin)
        #expect(named != nil && named != .idea(.dishes))
    }

    @Test func whatIsDoneStaysDone() {
        var today = TodayState()
        today.start(.idea(.dishes), at: at(14)); today.finish(at: at(14), calendar: berlin)
        today.hide(.dishes)
        #expect(today.done(at: at(14), calendar: berlin) == [.dishes])
    }

    /// The hour and the energy still count, so a night without ideas stays one. But the screen has to know why.
    @Test func knowsWhetherHiddenOnesWouldFit() {
        let calm = Array(fitting(3, .low))
        var today = state(hidden: calm, energy: .low, at: at(3))
        #expect(today.ideas(at: at(3)).isEmpty)
        #expect(today.offerOnShield(at: at(3), calendar: berlin) == nil)
        #expect(today.hidesFittingIdeas(at: at(3), calendar: berlin))
        for idea in calm { today.showAgain(idea) }
        #expect(!today.hidesFittingIdeas(at: at(3), calendar: berlin))

        // These don't fit at night anyway.
        today = state(hidden: [.run, .dishes], energy: .low, at: at(3))
        #expect(!today.hidesFittingIdeas(at: at(3), calendar: berlin))
        // This one is done, so it wouldn't come back today.
        today = state(energy: .low, at: at(3))
        today.start(.idea(calm[0]), at: at(3)); today.finish(at: at(3), calendar: berlin)
        today.hide(calm[0])
        #expect(!today.hidesFittingIdeas(at: at(3), calendar: berlin))
    }
}

@Suite struct AnyChoiceTests {
    /// Whatever someone chooses and hides: as long as something is left, there are ideas, and never always the same.
    @Test func alwaysOffersWhatIsLeft() {
        for seed in 0..<600 {
            var random = SplitMix(state: UInt64(seed))
            let hour = Int.random(in: 0..<24, using: &random), now = at(hour)
            let energy = ([nil] + Energy.allCases).randomElement(using: &random)!
            let interests = Set(Interest.allCases.shuffled(using: &random).prefix(Int.random(in: 0...9, using: &random)))
            let hidden = IdeaID.allCases.shuffled(using: &random).prefix(Int.random(in: 0...IdeaID.allCases.count, using: &random))
            var today = state(interests, hidden: Array(hidden), energy: energy, at: now)
            var left = fitting(hour, energy).subtracting(hidden)
            if let done = left.randomElement(using: &random), Bool.random(using: &random) {
                today.start(.idea(done), at: now); today.finish(at: now, calendar: berlin)
                left.remove(done)
            }
            let matching = left.intersection(ideas(of: interests))
            let comment: Comment = "seed \(seed): \(left.count) left at \(hour):00 for \(interests)"

            var before: [IdeaID] = [], seen: Set<IdeaID> = []
            for _ in 0..<max(1, left.count) {
                let offered = today.ideas(at: now)
                #expect(offered.count == min(3, left.count), comment)
                #expect(Set(offered).count == offered.count, comment)
                #expect(left.isSuperset(of: offered), comment)
                #expect(today.offerOnShield(at: now, calendar: berlin) == offered.first.map(Offer.idea), comment)
                // Nothing twice in a row, unless there's too little left.
                #expect(Set(offered).intersection(before).count == max(0, before.count + offered.count - left.count), comment)
                if left.count > 1 { #expect(offered.first != before.first, comment) }
                if matching.count > 1 { #expect(!matching.isDisjoint(with: offered), comment) }
                before = offered
                seen.formUnion(offered)
                today.moveOn(at: now)
            }
            // The others stay possible: every single one gets its turn.
            #expect(seen == left, comment)
        }
    }
}

@Suite struct StoredChoicesTests {
    @Test func surviveBeingStoredAndANewDay() throws {
        let defaults = try #require(UserDefaults(suiteName: "interests.\(UUID().uuidString)"))
        var today = state([.music, .art], hidden: [.run])
        TodayStore(defaults: defaults).save(today)
        #expect(TodayStore(defaults: defaults).load() == today)
        // The shield reads what the app stored, and has to come to the same result.
        #expect(TodayStore(defaults: defaults).load().ideas() == today.ideas())

        today.setEnergy(.low, at: at(9, day: 11), calendar: berlin)
        #expect(today.interests == [.music, .art])
        #expect(today.hidden == [.run])
    }

    /// What version 0.5.0 wrote. It didn't know about either.
    @Test func dataFromBeforeKeepsEverythingElse() throws {
        let defaults = try #require(UserDefaults(suiteName: "interests.\(UUID().uuidString)"))
        defaults.set(Data(#"{"day":"2027-01-10","storedEnergy":1,"storedDone":["dishes"],"storedSeen":["run"]}"#.utf8), forKey: "todayState.v1")
        var today = TodayStore(defaults: defaults).load()
        #expect(today.done(at: at(15), calendar: berlin) == [.dishes])
        #expect(today.interests.isEmpty)
        #expect(today.hidden.isEmpty)
        today.hide(.laundry)
        today.toggle(.household)
        #expect(today.hidden == [.laundry])
        #expect(today.interests == [.household])
    }

    /// Whoever goes back to an older version must not lose everything because of a single idea it doesn't know.
    @Test func namesFromALaterVersionStay() throws {
        let defaults = try store("""
            {"day":"2027-01-10","storedEnergy":1,"storedDone":["dishes","waterPlants"],"storedSeen":["readACard","run"],\
            "storedOnTop":["readACard"],"storedInterests":["gardening","sport"],"storedHidden":["feedTheCat","sketch"]}
            """)
        var today = TodayStore(defaults: defaults).load()
        #expect(today.energy(at: at(15), calendar: berlin) == .medium)
        #expect(today.done(at: at(15), calendar: berlin) == [.dishes])
        #expect(today.interests == [.sport])
        #expect(today.hidden == [.sketch])
        #expect(today.ideas().count == 3)

        // Everything that writes to the same places leaves them alone.
        today.hide(.laundry); today.hide(.trash)
        today.showAgain(.sketch)
        today.toggle(.music); today.toggle(.sport)
        today.moveOn()
        today.start(.idea(.tidyUp), at: at(15)); today.finish(at: at(15), calendar: berlin)
        TodayStore(defaults: defaults).save(today)
        #expect(TodayStore(defaults: defaults).load() == today)
        let stored = try names(in: defaults)
        #expect(stored["storedDone"] == ["dishes", "waterPlants", "tidyUp"])
        #expect(stored["storedSeen"]?.prefix(2) == ["readACard", "run"])
        #expect(stored["storedOnTop"]?.first == "readACard")
        #expect(stored["storedInterests"].map(Set.init) == ["gardening", "music"])
        #expect(stored["storedHidden"] == ["feedTheCat", "laundry", "trash"])
    }

    /// What can't be read is missing, and nothing else.
    @Test(arguments: [
        #""storedPlan":{"idea":"waterPlants","startedAt":0}"#, #""storedPlan":{"event":"concert","startedAt":0}"#,
        #""storedEnergy":7"#, #""storedSeen":"run""#, #""storedOnTop":7"#, #""storedDone":null"#, #""day":[]"#,
    ]) func oneUnreadableFieldTakesNothingElseAlong(field: String) throws {
        let defaults = try store(#"{\#(field),"storedInterests":["sport"],"storedHidden":["run"]}"#)
        var today = TodayStore(defaults: defaults).load()
        #expect(today.interests == [.sport])
        #expect(today.hidden == [.run])
        #expect(today.plan(at: Date(timeIntervalSinceReferenceDate: 0)) == nil)
        #expect(today.offerOnShield(at: at(14), calendar: berlin) == today.ideas().first.map(Offer.idea))
        today.start(.idea(.dishes), at: at(14))
        TodayStore(defaults: defaults).save(today)
        #expect(TodayStore(defaults: defaults).load() == today)
    }

    private func store(_ json: String) throws -> UserDefaults {
        let defaults = try #require(UserDefaults(suiteName: "interests.\(UUID().uuidString)"))
        defaults.set(Data(json.utf8), forKey: "todayState.v1")
        return defaults
    }

    /// What another version finds, without help from this one.
    private func names(in defaults: UserDefaults) throws -> [String: [String]] {
        let data = try #require(defaults.data(forKey: "todayState.v1"))
        let fields = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return fields.compactMapValues { $0 as? [String] }
    }
}

/// The shield names one thing and may point to Aufblick for more ideas. Only if there are some.
@Suite struct MoreIdeasTests {
    private let calm = Array(fitting(3, .low))

    private func hasMore(_ today: TodayState) -> Bool { today.hasIdeasBeyondFirst(at: at(3), calendar: berlin) }

    @Test func theOneOnTheShieldDoesNotCount() {
        var today = state(hidden: Array(calm.dropFirst(2)), energy: .low, at: at(3))
        #expect(hasMore(today))
        today.hide(calm[1])
        #expect(today.offerOnShield(at: at(3), calendar: berlin) == .idea(calm[0]))
        #expect(!hasMore(today))
        today.hide(calm[0])
        #expect(!hasMore(today))
    }

    /// Besides what is under way, a single idea is one more.
    @Test func besidesAPlanOneIsEnough() {
        var today = state(hidden: Array(calm.dropFirst(2)), energy: .low, at: at(3))
        today.start(.idea(calm[0]), at: at(3))
        #expect(hasMore(today))
        today.hide(calm[1])
        #expect(!hasMore(today))
    }
}

/// The start button offers other things to do while it fills.
@Suite struct IdeasInTheButtonTests {
    private func inButton(_ today: TodayState, at now: Date = at(14), seed: UInt64 = 1) -> [IdeaID] {
        var random = SplitMix(state: seed)
        return today.ideasForTheWait(at: now, calendar: berlin, using: &random)
    }

    /// Everything that fits, once each, and nothing else.
    @Test func onlyWhatFitsAndNothingTwice() {
        for hour in 0..<24 {
            for energy in [nil] + Energy.allCases.map(Optional.some) {
                let ideas = inButton(state(energy: energy, at: at(hour)), at: at(hour))
                #expect(ideas.count == Set(ideas).count)
                #expect(Set(ideas) == fitting(hour, energy), "\(hour):00")
                // Enough for the emergency pass, whatever the hour.
                #expect(ideas.count >= 6, "\(hour):00")
            }
        }
    }

    @Test func notWhatIsHiddenDoneOrUnderWay() {
        var today = state(hidden: [.run, .laundry])
        today.start(.idea(.dishes), at: at(14)); today.finish(at: at(14), calendar: berlin)
        today.start(.idea(.tidyUp), at: at(14))
        #expect(Set(inButton(today)) == fitting(14).subtracting([.run, .laundry, .dishes, .tidyUp]))
        #expect(inButton(state(hidden: IdeaID.allCases)).isEmpty)
    }

    /// Those on Today were just there, and the picker offers them for afterwards as well.
    @Test func whatIsOnScreenAlreadyComesLast() {
        for seed in 0..<50 as Range<UInt64> {
            for interests in [[], [.sport, .art]] as [Set<Interest>] {
                let today = state(interests)
                #expect(Set(inButton(today, seed: seed).suffix(TodayState.ideaCount)) == Set(today.ideas()))
            }
        }
    }

    /// As on Today, interests only decide about the order.
    @Test func interestsComeFirst() {
        for seed in 0..<50 as Range<UInt64> {
            let today = state([.nature]), ideas = inButton(today, seed: seed)
            let matching = fitting(14).intersection(AufblickCoreTests.ideas(of: [.nature])).subtracting(today.ideas())
            #expect(!matching.isEmpty && Set(ideas.prefix(matching.count)) == matching)
            #expect(Set(ideas) == fitting(14))
        }
    }

    /// Whoever sets out again sees something else.
    @Test func everyWaitHasAnotherOrder() {
        let first = Set((0..<100 as Range<UInt64>).map { inButton(state(), seed: $0)[0] })
        #expect(first.count > 10)
    }
}
