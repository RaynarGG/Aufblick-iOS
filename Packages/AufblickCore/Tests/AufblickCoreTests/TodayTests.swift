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

private func ideas(_ today: TodayState, _ now: Date) -> [IdeaID] {
    today.ideas(at: now, calendar: berlin).map(\.id)
}

@Suite struct IdeasForTodayTests {
    @Test func offersThreeDifferentFittingIdeas() {
        for hour in 9..<20 {
            let offered = ideas(TodayState(), at(hour))
            #expect(Set(offered).count == 3)
            #expect(Set(offered).isSubset(of: IdeaCatalog.fitting(hour: hour, energy: nil).map(\.id)))
        }
    }

    /// The shield and the app are separate processes and have to show the same idea.
    @Test func staysTheSameWhileNothingChanges() {
        #expect(ideas(TodayState(), at(14)) == ideas(TodayState(), at(14, 40)))
    }

    @Test func respectsTheEnergy() {
        var today = TodayState()
        today.setEnergy(.low, at: at(14), calendar: berlin)
        let easy = Set(IdeaCatalog.fitting(hour: 14, energy: .low).map(\.id))
        #expect(Set(ideas(today, at(14))).isSubset(of: easy))
    }

    @Test func showsOthersUntilAllHaveHadTheirTurn() {
        var today = TodayState()
        let all = IdeaCatalog.fitting(hour: 14, energy: nil).count
        var seen: Set<IdeaID> = []
        for _ in 0..<(all / TodayState.ideaCount) {
            let offered = ideas(today, at(14))
            #expect(seen.isDisjoint(with: offered))
            seen.formUnion(offered)
            today.showOtherIdeas(at: at(14), calendar: berlin)
        }
        #expect(ideas(today, at(14)).count == 3)
    }

    @Test func offersOthersOnlyWhenThereAreSome() {
        var today = TodayState()
        #expect(today.hasOtherIdeas(at: at(14), calendar: berlin))
        // Late at night only a few calm ideas are left.
        today.setEnergy(.low, at: at(3), calendar: berlin)
        for idea in IdeaCatalog.fitting(hour: 3, energy: .low).dropLast(TodayState.ideaCount) {
            #expect(today.hasOtherIdeas(at: at(3), calendar: berlin))
            today.start(.idea(idea.id), at: at(3)); today.finish(at: at(3), calendar: berlin)
        }
        #expect(!today.hasOtherIdeas(at: at(3), calendar: berlin))
    }

    @Test func othersAreNewEvenAfterFinishingEverythingOnOffer() {
        for hour in 0..<24 {
            for energy in Energy.allCases {
                var today = TodayState()
                let now = at(hour)
                today.setEnergy(energy, at: now, calendar: berlin)
                for idea in ideas(today, now) { today.start(.idea(idea), at: now); today.finish(at: now, calendar: berlin) }
                guard today.hasOtherIdeas(at: now, calendar: berlin) else { continue }
                let before = ideas(today, now)
                today.showOtherIdeas(at: now, calendar: berlin)
                #expect(ideas(today, now) != before, "\(hour):00, energy \(energy)")
            }
        }
    }

    @Test func finishingOneDoesNotBringBackTheOthers() {
        var today = TodayState()
        today.start(.idea(ideas(today, at(14))[0]), at: at(14)); today.finish(at: at(14), calendar: berlin)
        let before = ideas(today, at(14))
        today.showOtherIdeas(at: at(14), calendar: berlin)
        #expect(Set(before).isDisjoint(with: ideas(today, at(14))))
    }

    @Test func anotherDayBringsAnotherSelection() {
        #expect((10..<15).map { ideas(TodayState(), at(14, day: $0)) }.count == Set((10..<15).map { ideas(TodayState(), at(14, day: $0)) }).count)
    }

    @Test func atNightItOffersWhatThereIs() {
        var today = TodayState()
        today.setEnergy(.low, at: at(3), calendar: berlin)
        for idea in IdeaCatalog.fitting(hour: 3, energy: .low) { today.start(.idea(idea.id), at: at(3)); today.finish(at: at(3), calendar: berlin) }
        #expect(ideas(today, at(3)).isEmpty)
    }
}

@Suite struct DoingAnIdeaTests {
    @Test func startingAndFinishing() {
        var today = TodayState()
        today.start(.idea(.drinkWater), at: at(14))
        #expect(today.plan(at: at(14, 5))?.offer == .idea(.drinkWater))
        #expect(!ideas(today, at(14, 5)).contains(.drinkWater))

        today.finish(at: at(14, 6), calendar: berlin)
        #expect(today.plan(at: at(14, 6)) == nil)
        #expect(today.done(at: at(15), calendar: berlin) == [.drinkWater])
        for _ in 0..<20 {
            #expect(!ideas(today, at(14, 7)).contains(.drinkWater))
            today.showOtherIdeas(at: at(14), calendar: berlin)
        }
    }

    /// Leaving the app asks for new ideas, but nobody has seen the old ones behind the plan.
    @Test func ideasBehindAPlanAreNotUsedUp() {
        var today = TodayState()
        today.start(.idea(.goToSleep), at: at(14))
        let before = ideas(today, at(14))
        today.showOtherIdeas(at: at(14, 5), calendar: berlin)
        #expect(ideas(today, at(14, 5)) == before)
    }

    @Test func givingUpCostsNothing() {
        var today = TodayState()
        today.start(.idea(.drinkWater), at: at(14))
        today.cancel()
        #expect(today.plan(at: at(14, 1)) == nil)
        #expect(today.done(at: at(14, 1), calendar: berlin).isEmpty)
    }

    /// Yesterday's evening walk is no longer what someone is doing in the morning.
    @Test func aPlanIsForgottenAfterThreeHours() {
        var today = TodayState()
        today.start(.idea(.freshAir), at: at(23))
        #expect(today.plan(at: at(1, 59, day: 11)) != nil)
        #expect(today.plan(at: at(2, 1, day: 11)) == nil)
    }

    @Test func finishingAfterMidnightCountsForTheNewDay() {
        var today = TodayState()
        today.start(.idea(.drinkWater), at: at(14)); today.finish(at: at(14, 5), calendar: berlin)
        today.start(.idea(.goToSleep), at: at(23, 50)); today.finish(at: at(0, 5, day: 11), calendar: berlin)
        #expect(today.done(at: at(1, day: 11), calendar: berlin) == [.goToSleep])
    }

    @Test func aNewDayStartsFresh() {
        var today = TodayState()
        today.setEnergy(.low, at: at(14), calendar: berlin)
        today.start(.idea(.drinkWater), at: at(14)); today.finish(at: at(14, 5), calendar: berlin)
        #expect(today.energy(at: at(8, day: 11), calendar: berlin) == nil)
        #expect(today.done(at: at(8, day: 11), calendar: berlin).isEmpty)
    }

    @Test func survivesBeingStored() throws {
        let defaults = try #require(UserDefaults(suiteName: "today.\(UUID().uuidString)"))
        let store = TodayStore(defaults: defaults)
        #expect(store.load() == TodayState())
        var today = TodayState()
        today.setEnergy(.high, at: at(14), calendar: berlin)
        today.start(.idea(.run), at: at(14))
        store.save(today)
        #expect(store.load() == today)
    }
}
