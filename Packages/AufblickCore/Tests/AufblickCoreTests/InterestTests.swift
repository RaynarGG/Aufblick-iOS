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
    func first(at now: Date = at(14)) -> Offer? { first(at: now, calendar: berlin) }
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
        #expect(ideas(of: [.sport]) == [.workOut, .run, .pushUps])
        #expect(ideas(of: [.music]) == [.practiceMusic, .newMusic])
        #expect(ideas(of: [.reading]) == [.readPages, .readingNote])
        #expect(ideas(of: [.nature]) == [.timeOutdoors, .photoOutside, .freshAir])
        #expect(ideas(of: [.technology]) == [.techTutorial, .personalProject])
        #expect(ideas(of: [.cooking]) == [.cookSomethingNew, .cookAbroad])
        #expect(ideas(of: [.art]) == [.createSomething, .sketch])
        #expect(ideas(of: [.social]) == [.sendMessage, .callSomeone, .makePlans, .getTogether, .groupActivity])
        #expect(ideas(of: [.household]) == [.tidyUp, .laundry, .dishes, .cleanSurface, .trash, .declutter])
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

    /// Up to two rows for the interests. The last one always belongs to whoever is next, so nobody only cooks.
    @Test(arguments: Interest.allCases) func theirIdeasComeFirst(interest: Interest) {
        for hour in 0..<24 {
            for energy in [nil] + Energy.allCases {
                let now = at(hour)
                let offered = state([interest], energy: energy, at: now).ideas(at: now)
                let matching = fitting(hour, energy).intersection(ideas(of: [interest]))
                let expected = min(2, matching.count)
                #expect(matching.isSuperset(of: offered.prefix(expected)), "\(hour):00, \(offered)")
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
                #expect(matching.isSuperset(of: today.ideas().prefix(min(2, matching.count))), "\(interest)")
            }
            before.moveOn()
        }
    }

    /// The same idea at the top every single time would soon be overlooked.
    @Test(arguments: Interest.allCases) func theFirstOneKeepsChanging(interest: Interest) {
        var today = state([interest])
        var before: [IdeaID] = []
        for _ in 0..<30 {
            let offered = today.ideas()
            #expect(Set(offered).isDisjoint(with: before))
            before = offered
            today.moveOn()
        }
    }

    /// More often than the others, or the choice would mean nothing.
    @Test(arguments: Interest.allCases) func theyComeUpMoreOften(interest: Interest) {
        var today = state([interest])
        var count: [IdeaID: Int] = [:]
        for _ in 0..<60 {
            for idea in today.ideas() { count[idea, default: 0] += 1 }
            today.moveOn()
        }
        let matching = ideas(of: [interest]).intersection(fitting(14))
        let others = fitting(14).subtracting(matching)
        let most = others.map { count[$0, default: 0] }.max() ?? 0
        for idea in matching { #expect(count[idea, default: 0] >= 2 * most, "\(idea): \(count)") }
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

    /// Whoever hides one is still looking at the other two.
    @Test func theOthersStay() {
        for interests in [[], [.sport], Set(Interest.allCases)] as [Set<Interest>] {
            var today = state(interests)
            for _ in 0..<8 {
                let before = today.ideas()
                for idea in before {
                    var next = today
                    next.hide(idea)
                    #expect(Set(next.ideas()).isSuperset(of: Set(before).subtracting([idea])), "\(before) without \(idea)")
                    #expect(next.ideas().count == 3)
                }
                today.moveOn()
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
        #expect(today.first() != nil)
        #expect(today.first() != .idea(.dishes))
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
        #expect(today.first(at: at(3)) == nil)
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
            let hidden = IdeaID.allCases.shuffled(using: &random).prefix(Int.random(in: 0...35, using: &random))
            var today = state(interests, hidden: Array(hidden), energy: energy, at: now)
            var left = fitting(hour, energy).subtracting(hidden)
            if let done = left.randomElement(using: &random), Bool.random(using: &random) {
                today.start(.idea(done), at: now); today.finish(at: now, calendar: berlin)
                left.remove(done)
            }
            let comment: Comment = "seed \(seed): \(left.count) left at \(hour):00 for \(interests)"

            var before: [IdeaID] = [], seen: Set<IdeaID> = []
            for _ in 0..<max(1, left.count) {
                let offered = today.ideas(at: now)
                #expect(offered.count == min(3, left.count), comment)
                #expect(Set(offered).count == offered.count, comment)
                #expect(left.isSuperset(of: offered), comment)
                #expect(today.first(at: now) == offered.first.map(Offer.idea), comment)
                // Nothing twice in a row, unless there's too little left.
                #expect(Set(offered).intersection(before).count == max(0, before.count + offered.count - left.count), comment)
                if left.count > 3 { #expect(offered.first != before.first, comment) }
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
}
