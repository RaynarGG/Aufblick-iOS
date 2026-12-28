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

private func agenda(_ texts: String...) -> Agenda {
    var list = ToDoList()
    for text in texts { list.add(text, at: at(8)) }
    return Agenda(today: TodayState(), toDos: list)
}

private extension Agenda {
    func toDo(_ index: Int) -> Offer { .toDo(toDos.open[index].id, text: toDos.open[index].text) }
    func ideas(at now: Date) -> [Idea] { today.ideas(at: now, calendar: berlin) }
    func open(_ selected: Offer.ID? = nil, at now: Date = at(14)) -> Offer? {
        openOffer(selected: selected, at: now, calendar: berlin)
    }
    func doneCount(at now: Date) -> Int { doneCount(at: now, calendar: berlin) }
}

/// Someone who reached for an app sees one clear thing to do first, with or without a list.
@Suite struct WhatTodayShowsTests {
    @Test func theFirstThreeToDosInTheirOrder() {
        let agenda = agenda("a", "b", "c", "d")
        #expect(agenda.toDosOnToday.map(\.text) == ["a", "b", "c"])
    }

    @Test func finishedOnesMakeRoomForTheNext() {
        var agenda = agenda("a", "b", "c", "d")
        agenda.check(agenda.toDos.open[1].id, at: at(9))
        #expect(agenda.toDosOnToday.map(\.text) == ["a", "c", "d"])
    }

    @Test func theFirstToDoIsOpen() {
        let agenda = agenda("a", "b")
        #expect(agenda.open() == agenda.toDo(0))
    }

    @Test func withoutToDosTheFirstIdeaIsOpen() {
        let agenda = agenda()
        #expect(agenda.open() == .idea(agenda.ideas(at: at(14))[0].id))
    }

    @Test func aTapOpensAnotherOne() {
        let agenda = agenda("a", "b")
        #expect(agenda.open(agenda.toDo(1).id) == agenda.toDo(1))
        let idea = agenda.ideas(at: at(14))[2].id
        #expect(agenda.open(.idea(idea)) == .idea(idea))
    }

    @Test func whenTheChosenOneIsGoneTheFirstOneOpensAgain() {
        var agenda = agenda("a", "b")
        let chosen = agenda.toDo(1).id
        agenda.changeToDos { $0.delete($0.open[1].id) }
        #expect(agenda.open(chosen) == agenda.toDo(0))
        #expect(agenda.open(.idea(.goToSleep)) == agenda.toDo(0))
    }

    @Test func whenThereIsNothingNothingIsOpen() {
        var agenda = agenda()
        agenda.changeToday { $0.setEnergy(.low, at: at(3), calendar: berlin) }
        for idea in IdeaCatalog.fitting(hour: 3, energy: .low) {
            agenda.start(.idea(idea.id), at: at(3))
            agenda.finish(at: at(3), calendar: berlin)
        }
        #expect(agenda.open(at: at(3)) == nil)
    }

    /// The shield only knows `TodayState`. It has to name exactly what Today then opens with.
    @Test func theShieldNamesTheSame() {
        var agenda = agenda()
        func expectTheSame(_ comment: Comment) {
            for hour in 0..<24 {
                #expect(agenda.today.first(at: at(hour), calendar: berlin) == agenda.open(at: at(hour)), comment)
            }
        }
        expectTheSame("no to-dos")
        agenda.add("a\nb", at: at(9), calendar: berlin); expectTheSame("added")
        agenda.changeToDos { $0.move(from: 1, to: 0) }; expectTheSame("moved")
        agenda.changeToDos { $0.rename($0.open[0].id, to: "c") }; expectTheSame("renamed")
        agenda.check(agenda.toDos.open[0].id, at: at(9)); expectTheSame("checked off")
        agenda.changeToDos { $0.delete($0.open[0].id) }; expectTheSame("deleted")
        agenda.changeToDos { $0.undoDelete() }; expectTheSame("undone")
        agenda.uncheck(agenda.toDos.done[0].id); expectTheSame("reopened")
    }

    /// The shield is another process, so it only knows what was stored.
    @Test func theShieldNamesTheSameAfterRandomChanges() throws {
        for seed in 0..<200 {
            var random = SplitMix(state: UInt64(seed))
            var agenda = agenda()
            var now = at(8)
            for step in 0..<60 {
                now += Double(Int.random(in: 1...7200, using: &random))
                let toDo = agenda.toDos.items.randomElement(using: &random)?.id ?? UUID()
                switch Int.random(in: 0..<16, using: &random) {
                case 0, 1: agenda.add("\(step)", at: now, calendar: berlin)
                case 2: agenda.check(toDo, at: now)
                case 3: agenda.uncheck(toDo)
                case 4: agenda.changeToDos { $0.delete(toDo) }
                case 5: agenda.changeToDos { $0.undoDelete() }
                case 6: agenda.changeToDos { $0.rename(toDo, to: "new \(step)") }
                case 7: if let offer = agenda.open(at: now) { agenda.start(offer, at: now) }
                case 8: agenda.finish(at: now, calendar: berlin)
                case 9: agenda.changeToday { $0.showOtherIdeas(at: now, calendar: berlin) }
                case 10:
                    let before = agenda.today, offered = before.ideas(at: now, calendar: berlin)
                    guard let idea = offered.randomElement(using: &random) else { break }
                    agenda.changeToday { $0.hide(idea.id) }
                    // The others stay on screen, and undoing brings back the very same three.
                    var today = agenda.today
                    #expect(Set(today.ideas(at: now, calendar: berlin)).isSuperset(of: Set(offered).subtracting([idea])), "seed \(seed)")
                    today.showAgain(idea.id)
                    #expect(today.ideas(at: now, calendar: berlin) == offered, "seed \(seed)")
                case 11: agenda.changeToday { today in today.hidden.randomElement(using: &random).map { today.showAgain($0) } }
                case 12: agenda.changeToday { $0.toggle(Interest.allCases.randomElement(using: &random)!) }
                case 13:
                    let offers = agenda.offersForAfterwards(at: now, calendar: berlin)
                    let minutes = SessionRules.choices.randomElement(using: &random)!
                    agenda.planForAfterwards(offers.randomElement(using: &random), from: now + Double(minutes) * 60)
                // As when the app becomes active again.
                case 14: agenda.reload(today: agenda.today, toDos: agenda.toDos)
                default: agenda.changeToday { $0.setEnergy(Energy.allCases.randomElement(using: &random)!, at: now, calendar: berlin) }
                }
                let stored = try JSONDecoder().decode(TodayState.self, from: JSONEncoder().encode(agenda.today))
                #expect(stored == agenda.today, "seed \(seed)")
                #expect(stored.first(at: now, calendar: berlin) == agenda.open(at: now), "seed \(seed)")
                if case .toDo(let id, let text) = agenda.today.plan(at: now)?.offer {
                    #expect(agenda.toDos.open.contains { $0.id == id && $0.text == text }, "seed \(seed)")
                }
                let offers = agenda.offersForAfterwards(at: now, calendar: berlin), plan = agenda.today.plan(at: now)?.offer
                #expect(offers.count <= 3 && Set(offers.map(\.id)).count == offers.count, "seed \(seed)")
                #expect(plan == nil || offers.first == plan, "seed \(seed)")
                #expect(agenda.today.ideas(at: now, calendar: berlin).isEmpty || offers.contains { if case .idea = $0 { true } else { false } }, "seed \(seed)")
                // Also when the time of day, the energy or the list changes, two ideas about the interests mean that one is there.
                let today = agenda.today
                var gone = Set(today.hidden + today.done(at: now, calendar: berlin))
                if case .idea(let idea) = today.plan(at: now)?.offer { gone.insert(idea) }
                let matching = IdeaCatalog.fitting(hour: berlin.component(.hour, from: now), energy: today.energy(at: now, calendar: berlin))
                    .filter { $0.interest.map(today.interests.contains) == true && !gone.contains($0.id) }
                #expect(matching.count < 2 || today.ideas(at: now, calendar: berlin).contains(where: matching.contains), "seed \(seed)")
            }
        }
    }
}

@Suite struct DoingAToDoTests {
    @Test func finishingChecksItOff() {
        var agenda = agenda("a", "b")
        agenda.start(agenda.toDo(1), at: at(14))
        #expect(agenda.today.plan(at: at(14))?.offer == agenda.toDo(1))
        let finished = agenda.finish(at: at(14, 20), calendar: berlin)
        #expect(finished.map(\.id) == .toDo(agenda.toDos.done[0].id))
        #expect(agenda.toDos.done.map(\.text) == ["b"])
        #expect(agenda.today.plan(at: at(14, 20)) == nil)
    }

    @Test func givingUpKeepsItOpen() {
        var agenda = agenda("a")
        agenda.start(agenda.toDo(0), at: at(14))
        agenda.changeToday { $0.cancel() }
        #expect(agenda.toDos.open.count == 1)
        #expect(agenda.today.plan(at: at(14)) == nil)
    }

    @Test func finishingWithoutAPlanDoesNothing() {
        var agenda = agenda("a")
        let before = agenda
        #expect(agenda.finish(at: at(14), calendar: berlin) == nil)
        #expect(agenda == before)
    }

    /// The list can change while a to-do is under way, and the shield would still name it.
    @Test func thePlanFollowsTheList() {
        var agenda = agenda("a", "b")
        agenda.start(agenda.toDo(0), at: at(14))
        agenda.changeToDos { $0.rename($0.open[0].id, to: "c") }
        #expect(agenda.today.plan(at: at(14, 5))?.offer == agenda.toDo(0))
        #expect(agenda.today.plan(at: at(14, 5))?.startedAt == at(14))

        var deleted = agenda
        deleted.changeToDos { $0.delete($0.open[0].id) }
        #expect(deleted.today.plan(at: at(14, 5)) == nil)

        agenda.check(agenda.toDos.open[0].id, at: at(14, 5))
        #expect(agenda.today.plan(at: at(14, 5)) == nil)
    }

    @Test func aPlannedIdeaDoesNotCareAboutTheList() {
        var agenda = agenda("a")
        agenda.start(.idea(.drinkWater), at: at(14))
        agenda.check(agenda.toDos.open[0].id, at: at(14, 5))
        #expect(agenda.today.plan(at: at(14, 5))?.offer == .idea(.drinkWater))
    }

    @Test func toDosAndIdeasCountTogether() {
        var agenda = agenda("a", "b")
        agenda.start(.idea(.drinkWater), at: at(14)); agenda.finish(at: at(14), calendar: berlin)
        agenda.start(agenda.toDo(0), at: at(14)); agenda.finish(at: at(14), calendar: berlin)
        agenda.check(agenda.toDos.open[0].id, at: at(15))
        #expect(agenda.doneCount(at: at(15)) == 3)
        #expect(agenda.doneCount(at: at(15, day: 11)) == 0)
    }
}

/// "Write Down One Thing" and "Plan Tomorrow" ask for something the list is made for.
@Suite struct IdeasThatOpenTheListTests {
    @Test func theseTwoDo() {
        #expect(IdeaID.allCases.filter(\.opensToDos) == [.writeToDo, .planTomorrow])
    }

    @Test(arguments: [IdeaID.writeToDo, .planTomorrow]) func writingSomethingDownFinishesThem(idea: IdeaID) {
        var agenda = agenda()
        agenda.start(.idea(idea), at: at(19))
        #expect(agenda.add("a", at: at(19, 1), calendar: berlin) == .idea(idea))
        #expect(agenda.today.plan(at: at(19, 1)) == nil)
        #expect(agenda.doneCount(at: at(19, 1)) == 1)
        // More lines are more to-dos, but the idea is done only once.
        #expect(agenda.add("b", at: at(19, 2), calendar: berlin) == nil)
        #expect(agenda.doneCount(at: at(19, 2)) == 1)
        #expect(agenda.toDos.open.count == 2)
    }

    @Test func nothingWrittenIsNothingFinished() {
        var agenda = agenda()
        agenda.start(.idea(.writeToDo), at: at(14))
        #expect(agenda.add("  ", at: at(14), calendar: berlin) == nil)
        #expect(agenda.today.plan(at: at(14))?.offer == .idea(.writeToDo))
    }

    @Test func otherPlansGoOn() {
        var agenda = agenda()
        agenda.start(.idea(.freshAir), at: at(14))
        agenda.add("a", at: at(14, 5), calendar: berlin)
        #expect(agenda.today.plan(at: at(14, 5))?.offer == .idea(.freshAir))
    }
}

@Suite struct StoredTodayTests {
    /// What the first TestFlight build wrote. It has to survive the update.
    @Test func readsWhatTheFirstVersionStored() throws {
        let defaults = try #require(UserDefaults(suiteName: "agenda.\(UUID().uuidString)"))
        let start = at(14).timeIntervalSinceReferenceDate
        defaults.set(Data("""
            {"day":"2027-01-10","storedEnergy":1,"storedDone":["dishes"],"storedSeen":["run"],\
            "storedPlan":{"idea":"drinkWater","startedAt":\(start)}}
            """.utf8), forKey: "todayState.v1")
        let today = TodayStore(defaults: defaults).load()
        #expect(today.energy(at: at(15), calendar: berlin) == .medium)
        #expect(today.done(at: at(15), calendar: berlin) == [.dishes])
        #expect(today.plan(at: at(15))?.offer == .idea(.drinkWater))
        #expect(today.plan(at: at(15))?.startedAt == at(14))
    }

    @Test func aPlannedToDoSurvivesBeingStored() throws {
        let defaults = try #require(UserDefaults(suiteName: "agenda.\(UUID().uuidString)"))
        var agenda = agenda("a", "b")
        agenda.start(agenda.toDo(1), at: at(14))
        TodayStore(defaults: defaults).save(agenda.today)
        #expect(TodayStore(defaults: defaults).load() == agenda.today)
    }
}

/// Someone can paste a whole book into one line. The shield and Today only need its beginning.
@Suite struct VeryLongToDosTests {
    private let book = String(repeating: "Ä 👨‍👩‍👧 ", count: 50_000)

    @Test func theCopyForTheShieldIsShort() throws {
        var agenda = agenda()
        agenda.add(book, at: at(14), calendar: berlin)
        agenda.start(try #require(agenda.open()), at: at(14))
        #expect(try JSONEncoder().encode(agenda.today).count < 20_000)
        guard case .toDo(_, let text) = agenda.today.plan(at: at(14))?.offer else { Issue.record("No plan"); return }
        #expect(text.count == 200)
        #expect(text.hasSuffix("…"))
        #expect(book.hasPrefix(text.dropLast()))
    }

    @Test func theListKeepsEverything() {
        var agenda = agenda()
        agenda.add(book, at: at(14), calendar: berlin)
        #expect(agenda.toDos.open[0].text == book.trimmingCharacters(in: .whitespaces))
    }

    @Test(arguments: [1, 199, 200]) func ordinaryOnesStayAsTheyAre(length: Int) {
        let text = String(repeating: "a", count: length)
        let toDo = ToDo(text: text, position: 0, createdAt: at(14))
        #expect(Offer(toDo) == .toDo(toDo.id, text: text))
    }

    @Test func theShieldStillNamesTheSame() {
        var agenda = agenda()
        agenda.add(book, at: at(14), calendar: berlin)
        #expect(agenda.today.first(at: at(14), calendar: berlin) == agenda.open())
    }
}
