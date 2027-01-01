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
        today.openOffer(selected: selected, at: now, calendar: berlin)
    }
    func firstIdea(at now: Date = at(14)) -> Offer? { ideas(at: now).first.map { .idea($0.id) } }
    func onShield(at now: Date = at(14)) -> Offer? { today.offerOnShield(at: now, calendar: berlin) }
    func doneCount(at now: Date) -> Int { doneCount(at: now, calendar: berlin) }
}

/// Everything the shield could know, which is all that the app stores for it.
private func stored(_ today: TodayState) throws -> String {
    String(decoding: try JSONEncoder().encode(today), as: UTF8.self)
}

/// Someone who reached for an app sees one clear thing to do first.
@Suite struct WhatTodayShowsTests {
    @Test func withoutToDosTheFirstIdeaIsOpen() {
        let agenda = agenda()
        #expect(agenda.open() == agenda.firstIdea())
    }

    @Test func theFirstToDoComesBeforeTheIdeas() {
        let agenda = agenda("a", "b"), without = Agenda(today: TodayState(), toDos: ToDoList())
        #expect(agenda.open() == agenda.toDo(0))
        #expect(agenda.onShield() == agenda.toDo(0))
        // The others aren't there, so none of them can be open.
        #expect(agenda.open(agenda.toDo(1).id) == agenda.toDo(0))
        // The ideas are the same as without a list.
        #expect(agenda.ideas(at: at(14)) == without.ideas(at: at(14)))
    }

    @Test func aTapOpensAnotherOne() {
        for agenda in [agenda(), agenda("a", "b")] {
            for idea in agenda.ideas(at: at(14)) { #expect(agenda.open(.idea(idea.id)) == .idea(idea.id)) }
        }
        let agenda = agenda("a")
        #expect(agenda.open(agenda.toDo(0).id) == agenda.toDo(0))
    }

    @Test func whenTheChosenOneIsGoneTheFirstOneOpensAgain() {
        var agenda = agenda()
        let chosen = agenda.ideas(at: at(14))[1].id
        agenda.changeToday { $0.hide(chosen) }
        #expect(agenda.open(.idea(chosen)) == agenda.firstIdea())
        #expect(agenda.open(.idea(.goToSleep)) == agenda.firstIdea())
        agenda.add("a", at: at(14), calendar: berlin)
        #expect(agenda.open(.idea(chosen)) == agenda.toDo(0))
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

    /// The list has its own tab. Only its first open to-do leaves it. The shield, which is another process, doesn't even get
    /// to know another one, and forgets the first as soon as it's done, deleted or no longer the first.
    @Test func toDosStayInTheirList() throws {
        var agenda = agenda()
        let without = agenda.today
        func expectOnly(_ first: String?, _ comment: Comment) throws {
            let stored = try stored(agenda.today)
            for text in ["one", "two", "three", "four"] {
                #expect(stored.contains("secret \(text)") == (first == text), "\(comment.rawValue): \(text)")
            }
            for hour in 0..<24 {
                let now = at(hour), expected = first == nil ? agenda.firstIdea(at: now) : agenda.toDo(0)
                #expect(agenda.open(at: now) == expected, comment)
                #expect(agenda.onShield(at: now) == expected, comment)
            }
            if first == nil { #expect(agenda.today == without, comment) }
        }
        try expectOnly(nil, "empty")
        agenda.add("secret one\nsecret two\nsecret three", at: at(9), calendar: berlin); try expectOnly("one", "added")
        agenda.changeToDos { $0.move(from: 1, to: 0) }; try expectOnly("two", "moved")
        agenda.changeToDos { $0.rename($0.open[0].id, to: "secret four") }; try expectOnly("four", "renamed")
        let four = agenda.toDos.open[0].id
        agenda.check(four, at: at(9)); try expectOnly("one", "checked off")
        agenda.changeToDos { $0.delete($0.open[0].id) }; try expectOnly("three", "deleted")
        agenda.changeToDos { $0.undoDelete() }; try expectOnly("one", "undone")
        agenda.reload(today: agenda.today, toDos: agenda.toDos); try expectOnly("one", "read again")
        for toDo in agenda.toDos.open { agenda.check(toDo.id, at: at(9)) }
        try expectOnly(nil, "all done")
        agenda.uncheck(four); try expectOnly("four", "reopened")
    }

    /// Someone picked another one on the way into the apps, so it's their plan and comes first.
    @Test func aToDoSomeonePickedIsNamedInstead() throws {
        var agenda = agenda("first", "picked", "secret")
        let first = agenda.toDo(0), picked = agenda.toDo(1), id = agenda.toDos.open[1].id
        agenda.planForAfterwards(picked, from: at(14, 5))
        for minute in [2, 5, 9] { #expect(agenda.onShield(at: at(14, minute)) == picked) }
        #expect(try !stored(agenda.today).contains("secret"))
        // Nobody opens Aufblick in between, so the shield has to know what comes after the plan.
        #expect(agenda.onShield(at: at(17, 5)) == first)

        agenda.changeToDos { $0.delete(id) }
        #expect(agenda.onShield(at: at(14, 9)) == first)
        #expect(try !stored(agenda.today).contains("picked"))
        agenda.changeToDos { $0.undoDelete() }
        #expect(agenda.onShield(at: at(14, 9)) == picked)

        agenda.check(id, at: at(14, 9))
        #expect(agenda.onShield(at: at(14, 9)) == first)
        #expect(try !stored(agenda.today).contains("picked"))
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
                let habit = agenda.habits.items.randomElement(using: &random)?.id ?? UUID(), dayNow = DayKey(now, calendar: berlin)
                switch Int.random(in: 0..<25, using: &random) {
                case 0, 1: agenda.add("to-do \(step)", at: now, calendar: berlin)
                case 2: agenda.check(toDo, at: now)
                case 3: agenda.uncheck(toDo)
                case 4: agenda.changeToDos { $0.delete(toDo) }
                case 5: agenda.changeToDos { $0.undoDelete() }
                case 6: agenda.changeToDos { $0.rename(toDo, to: "new to-do \(step)") }
                case 7:
                    if let offer = agenda.offersForAfterwards(at: now, calendar: berlin).randomElement(using: &random) {
                        agenda.start(offer, at: now)
                    }
                case 8: agenda.finish(at: now, calendar: berlin)
                case 9: agenda.changeToday { $0.showOtherIdeas(at: now, calendar: berlin) }
                case 16: agenda.changeHabits(at: now, calendar: berlin) { $0.add("habit \(step)", on: dayNow) }
                case 17: agenda.checkHabit(habit, on: dayNow, at: now, calendar: berlin)
                case 18: agenda.uncheckHabit(habit, on: dayNow, at: now, calendar: berlin)
                case 19: agenda.changeHabits(at: now, calendar: berlin) { $0.delete(habit) }
                case 20: agenda.changeHabits(at: now, calendar: berlin) { $0.undoDelete() }
                case 21: agenda.changeHabits(at: now, calendar: berlin) { $0.rename(habit, to: "new habit \(step)") }
                case 22:
                    let weekdays = Set(Weekday.allCases.filter { _ in Bool.random(using: &random) })
                    agenda.changeHabits(at: now, calendar: berlin) { $0.setWeekdays(weekdays, of: habit, from: dayNow) }
                case 23, 24: agenda.leave(at: now, calendar: berlin)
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
                case 14: agenda.reload(today: agenda.today, toDos: agenda.toDos, habits: agenda.habits, at: now, calendar: berlin)
                default: agenda.changeToday { $0.setEnergy(Energy.allCases.randomElement(using: &random)!, at: now, calendar: berlin) }
                }
                let data = try JSONEncoder().encode(agenda.today)
                let stored = try JSONDecoder().decode(TodayState.self, from: data)
                #expect(stored == agenda.today, "seed \(seed)")
                let onOffer = agenda.today.habit(at: now, calendar: berlin)
                let first = agenda.toDos.open.first.map(Offer.init) ?? onOffer ?? agenda.firstIdea(at: now)
                #expect(stored.offerOnShield(at: now, calendar: berlin) == agenda.today.plan(at: now)?.offer ?? first, "seed \(seed)")
                #expect(agenda.open(at: now) == first, "seed \(seed)")
                // A habit is on offer if there is one left for today, and only such a one, with its current text. Opening the app on
                // one of the next days names the same one as the shield does without it.
                for ahead in 0..<8 {
                    let then = berlin.date(byAdding: .day, value: ahead, to: now)!, day = DayKey(then, calendar: berlin)
                    let left = agenda.habits.meant(for: day).filter { !$0.isDone(on: day) }.map(Offer.init)
                    let named = stored.habit(at: then, calendar: berlin)
                    #expect(named.map(left.contains) ?? left.isEmpty, "seed \(seed), \(ahead) days later")
                    var opened = agenda
                    opened.reload(today: stored, toDos: agenda.toDos, habits: agenda.habits, at: then, calendar: berlin)
                    #expect(opened.today.habit(at: then, calendar: berlin) == named, "seed \(seed), \(ahead) days later")
                }
                // Besides the plan and the first to-do, nothing in there comes from the list.
                var fields = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
                fields["storedPlan"] = nil
                fields["storedToDo"] = nil
                #expect(!"\(fields)".contains("to-do"), "seed \(seed)")
                if case .toDo(let id, let text) = agenda.today.plan(at: now)?.offer {
                    #expect(agenda.toDos.open.contains { $0.id == id && $0.text == text }, "seed \(seed)")
                }
                if case .habit(let id, let text) = agenda.today.plan(at: now)?.offer {
                    #expect(agenda.habits[id]?.text == text, "seed \(seed)")
                }
                let offers = agenda.offersForAfterwards(at: now, calendar: berlin), plan = agenda.today.plan(at: now)?.offer
                #expect(offers.count <= 3 && Set(offers.map(\.id)).count == offers.count, "seed \(seed)")
                #expect(plan == nil || offers.first == plan, "seed \(seed)")
                #expect(offers.count { if case .habit = $0 { true } else { false } } <= 1, "seed \(seed)")
                #expect(agenda.today.ideas(at: now, calendar: berlin).count <= (onOffer == nil ? 3 : 2), "seed \(seed)")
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

    /// What 0.6.0 wrote, together with the copy of the first to-do. That one leaves once the list says that it's done.
    @Test func readsWhatVersion060Stored() throws {
        let defaults = try #require(UserDefaults(suiteName: "agenda.\(UUID().uuidString)"))
        let start = at(14).timeIntervalSinceReferenceDate, id = "E3FB1FC1-10E2-4CA2-A1C4-6A00F7EFBD5A"
        defaults.set(Data("""
            {"day":"2027-01-10","storedEnergy":1,"storedDone":["dishes"],"storedSeen":["run"],"storedHidden":["laundry"],\
            "storedInterests":["sport"],"storedPlan":{"idea":"drinkWater","startedAt":\(start)},\
            "storedToDo":{"toDo":"\(id)","text":"Call the dentist"}}
            """.utf8), forKey: "todayState.v1")
        let store = TodayStore(defaults: defaults)
        var today = store.load()
        #expect(today.energy(at: at(15), calendar: berlin) == .medium)
        #expect(today.done(at: at(15), calendar: berlin) == [.dishes])
        #expect(today.hidden == [.laundry])
        #expect(today.interests == [.sport])
        #expect(today.offerOnShield(at: at(15), calendar: berlin) == .idea(.drinkWater))
        today.cancel()
        #expect(today.offerOnShield(at: at(15), calendar: berlin) == .toDo(try #require(UUID(uuidString: id)), text: "Call the dentist"))
        store.save(today)
        #expect(store.load() == today)

        let agenda = Agenda(today: today, toDos: ToDoList())
        #expect(agenda.onShield(at: at(15)) == agenda.firstIdea(at: at(15)))
        store.save(agenda.today)
        #expect(store.load() == agenda.today)
        #expect(!String(decoding: try #require(defaults.data(forKey: "todayState.v1")), as: UTF8.self).contains("dentist"))
    }

    @Test func aPlannedToDoSurvivesBeingStored() throws {
        let defaults = try #require(UserDefaults(suiteName: "agenda.\(UUID().uuidString)"))
        var agenda = agenda("a", "b")
        agenda.start(agenda.toDo(1), at: at(14))
        TodayStore(defaults: defaults).save(agenda.today)
        #expect(TodayStore(defaults: defaults).load() == agenda.today)
    }
}

/// The list can't always be opened at launch. Until it can, nobody knows what became of the to-dos in it, so what was stored
/// about them stays.
@Suite struct UnreadableListTests {
    /// What the last visit stored, and how the app starts when it can't open the list now.
    private func start(_ last: Agenda) -> Agenda {
        var agenda = Agenda(today: TodayState(), toDos: .unread)
        agenda.reload(today: last.today, toDos: .unread)
        return agenda
    }

    private func read(_ list: ToDoList, in agenda: inout Agenda) {
        var toDos = agenda.toDos
        toDos.putFirst(list.items)
        agenda.reload(today: agenda.today, toDos: toDos)
    }

    @Test func nothingEndsThePlanOrTheFirstToDo() throws {
        let changes: [(String, (inout Agenda) -> Void)] = [
            ("nothing", { _ in }),
            ("energy", { $0.changeToday { $0.setEnergy(.high, at: at(14), calendar: berlin) } }),
            ("other ideas", { $0.changeToday { $0.showOtherIdeas(at: at(17, 10), calendar: berlin) } }),
            ("an interest", { $0.changeToday { $0.toggle(.music) } }),
            ("hidden", { $0.changeToday { $0.hide(.dishes) } }),
            ("written", { $0.add("new", at: at(14), calendar: berlin) }),
            ("written and deleted", {
                $0.add("new", at: at(14), calendar: berlin)
                $0.changeToDos { $0.delete($0.open[0].id) }
                $0.changeToDos { $0.forgetDeleted() }
            }),
            ("opened again", { $0.reload(today: $0.today, toDos: $0.toDos) }),
        ]
        for (name, change) in changes {
            var last = agenda("first", "picked")
            let first = last.toDo(0), picked = last.toDo(1), list = last.toDos
            last.planForAfterwards(picked, from: at(14, 5))
            var agenda = start(last)
            change(&agenda)
            #expect(agenda.today.plan(at: at(14, 9))?.offer == picked, "\(name)")
            #expect(agenda.onShield(at: at(14, 9)) == picked, "\(name)")
            // Today shows what the shield names, also once the plan is over.
            #expect(agenda.today.firstToDo == first, "\(name)")
            #expect(agenda.open() == first, "\(name)")
            #expect(agenda.onShield(at: at(17, 5)) == first, "\(name)")
            // Another process only knows what was stored.
            #expect(try JSONDecoder().decode(TodayState.self, from: JSONEncoder().encode(agenda.today)) == agenda.today)

            read(list, in: &agenda)
            #expect(agenda.today.plan(at: at(14, 9))?.offer == picked, "\(name)")
            #expect(agenda.today.firstToDo == first, "\(name)")
        }
    }

    @Test func aListThatWasReadHasTheLastWord() {
        var last = agenda("first", "picked")
        last.planForAfterwards(last.toDo(1), from: at(14))
        var emptied = start(last)
        read(ToDoList(), in: &emptied)
        #expect(emptied.today.plan(at: at(14, 5)) == nil)
        #expect(emptied.today.firstToDo == nil)
        #expect(emptied.onShield() == emptied.firstIdea())

        var renamed = start(last), list = last.toDos
        list.rename(list.open[1].id, to: "new name")
        list.delete(list.open[0].id)
        read(list, in: &renamed)
        #expect(renamed.today.plan(at: at(14, 5))?.offer == .toDo(list.open[0].id, text: "new name"))
        #expect(renamed.today.firstToDo == .toDo(list.open[0].id, text: "new name"))
    }

    /// "Done" has to work although the list can't be opened, and the list learns about it later.
    @Test func whatIsDoneMeanwhileIsCheckedOffLater() {
        var last = agenda("first", "picked", "third")
        let list = last.toDos, first = list.open[0].id
        last.start(last.toDo(1), at: at(14))
        var agenda = start(last)
        #expect(agenda.finish(at: at(14, 5), calendar: berlin) == last.toDo(1))
        #expect(agenda.today.plan(at: at(14, 5)) == nil)
        #expect(agenda.doneCount(at: at(14, 5)) == 1)
        #expect(agenda.onShield() == last.toDo(0))
        agenda.check(first, at: at(14, 6))
        // Nobody knows the next one yet.
        #expect(agenda.today.firstToDo == nil)
        #expect(agenda.onShield() == agenda.firstIdea())
        #expect(agenda.doneCount(at: at(14, 6)) == 2)
        agenda.reload(today: agenda.today, toDos: agenda.toDos)
        #expect(agenda.today.firstToDo == nil)

        read(list, in: &agenda)
        #expect(agenda.toDos.open.map(\.text) == ["third"])
        #expect(agenda.toDos.done.map(\.text) == ["first", "picked"])
        #expect(agenda.toDos.done.map(\.doneAt) == [at(14, 6), at(14, 5)])
        #expect(agenda.doneCount(at: at(14, 6)) == 2)
        #expect(agenda.onShield() == agenda.toDo(0))
    }

    /// Someone who had nothing on their list writes something down. It stands below what was stored, if there is something.
    @Test func whatIsWrittenMeanwhileComesAfterwards() {
        var agenda = start(agenda())
        #expect(agenda.today.firstToDo == nil)
        agenda.add("new", at: at(14), calendar: berlin)
        #expect(agenda.today.firstToDo == agenda.toDo(0))
        agenda.check(agenda.toDos.open[0].id, at: at(14))
        #expect(agenda.today.firstToDo == nil)

        let last = AufblickCoreTests.agenda("first")
        agenda = start(last)
        agenda.add("new", at: at(14), calendar: berlin)
        #expect(agenda.today.firstToDo == last.toDo(0))
        agenda.check(last.toDos.open[0].id, at: at(14))
        #expect(agenda.today.firstToDo == agenda.toDo(0))
    }

    /// Undo and its end work for a plan from what was written meanwhile, too.
    @Test func aDeletedOneDoesNotComeBack() {
        var agenda = start(agenda())
        agenda.add("new", at: at(14), calendar: berlin)
        let new = agenda.toDo(0)
        agenda.start(new, at: at(14))
        agenda.changeToDos { $0.delete($0.open[0].id) }
        #expect(agenda.today.plan(at: at(14)) == nil)
        agenda.changeToDos { $0.undoDelete() }
        #expect(agenda.today.plan(at: at(14))?.offer == new)
        agenda.changeToDos { $0.delete($0.open[0].id) }
        agenda.changeToDos { $0.forgetDeleted() }
        #expect(agenda.today.plan(at: at(14)) == nil)
        #expect(agenda.today.firstToDo == nil)
    }

    /// The question on the way into the apps offers what Today shows.
    @Test func theFirstOneCanBePickedForAfterwards() {
        let last = agenda("first", "second")
        var agenda = start(last)
        agenda.add("new", at: at(14), calendar: berlin)
        let offers = agenda.offersForAfterwards(at: at(14), calendar: berlin)
        #expect(offers.prefix(2) == [last.toDo(0), agenda.toDo(0)])
        #expect(offers.count == 3)
        agenda.planForAfterwards(offers[0], from: at(14, 5))
        agenda.changeToday { $0.setEnergy(.low, at: at(14, 6), calendar: berlin) }
        #expect(agenda.today.plan(at: at(14, 6))?.offer == last.toDo(0))
        #expect(agenda.offersForAfterwards(at: at(14, 6), calendar: berlin).map(\.id).count { $0 == last.toDo(0).id } == 1)
    }
}

/// Someone can paste a whole book into one line. As a plan, on Today and on the shield, only its beginning is needed.
@Suite struct VeryLongToDosTests {
    private let book = String(repeating: "Ä 👨‍👩‍👧 ", count: 50_000)

    @Test func thePlanOnlyHasTheBeginning() throws {
        var agenda = agenda()
        agenda.add(book, at: at(14), calendar: berlin)
        let offer = try #require(agenda.offersForAfterwards(at: at(14), calendar: berlin).first)
        agenda.planForAfterwards(offer, from: at(14))
        #expect(agenda.onShield() == offer)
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
}
