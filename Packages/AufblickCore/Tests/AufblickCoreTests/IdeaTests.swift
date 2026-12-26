import Foundation
import Testing
@testable import AufblickCore

private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}()

private func at(_ hour: Int) -> Date {
    berlin.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: hour, minute: 30))!
}

private func fitting(hour: Int, energy: Energy? = nil) -> [IdeaID] {
    IdeaCatalog.fitting(hour: hour, energy: energy).map(\.id)
}

private func idea(_ id: IdeaID) -> Idea {
    IdeaCatalog.all.first { $0.id == id }!
}

@Suite struct DayTimeTests {
    @Test(arguments: [
        (0, DayTime.night), (6, .night), (7, .morning), (10, .morning), (11, .afternoon),
        (16, .afternoon), (17, .evening), (19, .evening), (20, .night), (23, .night),
    ])
    func boundaries(hour: Int, expected: DayTime) {
        #expect(DayTime(hour: hour) == expected)
    }
}

@Suite struct IdeaCatalogTests {
    @Test func holdsEveryIdeaExactlyOnce() {
        #expect(IdeaCatalog.all.map(\.id).sorted { $0.rawValue < $1.rawValue }
            == IdeaID.allCases.sorted { $0.rawValue < $1.rawValue })
    }

    /// The core has no texts, so this table mirrors the titles that name a duration.
    @Test func countsDownExactlyWhereTheTitleNamesADuration() {
        let titled: [IdeaID: Int] = [
            .freshAir: 10, .personalProject: 20, .workOut: 20, .practiceMusic: 15, .createSomething: 15, .tidyUp: 10,
        ]
        for idea in IdeaCatalog.all {
            #expect(idea.minutes == titled[idea.id], "\(idea.id)")
        }
    }

    @Test(arguments: 0..<24, Energy.allCases)
    func alwaysOffersAtLeastTwo(hour: Int, energy: Energy) {
        #expect(fitting(hour: hour, energy: energy).count >= 2)
    }

    @Test(arguments: [22, 23, 0, 1, 2, 3, 4, 5, 6, 7, 8])
    func nothingSocialAtNightOrEarly(hour: Int) {
        let social: Set<IdeaID> = [.sendMessage, .callSomeone, .makePlans, .getTogether, .groupActivity]
        #expect(social.isDisjoint(with: fitting(hour: hour)))
    }
}

@Suite struct FittingIdeasTests {
    @Test func onlyFittingTimeWindowAndEnergy() {
        for hour in 0..<24 {
            for id in fitting(hour: hour, energy: .medium) {
                let idea = idea(id)
                #expect(idea.times.contains(DayTime(hour: hour)))
                #expect(idea.energy.rawValue <= Energy.medium.rawValue)
                if let hours = idea.hours {
                    #expect(hours.contains(hour) || hours.contains(hour + 24))
                }
            }
        }
    }

    @Test func windowRunsPastMidnight() {
        #expect(!fitting(hour: 20).contains(.goToSleep))
        for hour in [21, 23, 0, 6] {
            #expect(fitting(hour: hour).contains(.goToSleep))
        }
        #expect(!fitting(hour: 7).contains(.goToSleep))
    }

    @Test func noEnergyMeansNoFilter() {
        #expect(fitting(hour: 14).contains(.personalProject))
        #expect(!fitting(hour: 14, energy: .medium).contains(.personalProject))
    }
}
