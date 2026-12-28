import Foundation
import Testing
@testable import AufblickCore

private let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}()

private func at(_ hour: Int, _ minute: Int = 0, _ second: Int = 0, day: Int = 10) -> Date {
    berlin.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute, second: second))!
}

private func agenda(_ texts: String...) -> Agenda {
    var list = ToDoList()
    for text in texts { list.add(text, at: at(8)) }
    return Agenda(today: TodayState(), toDos: list)
}

private extension Agenda {
    func toDo(_ index: Int) -> Offer { .toDo(toDos.open[index].id, text: toDos.open[index].text) }
    func offers(at now: Date = at(14)) -> [Offer] { offersForAfterwards(at: now, calendar: berlin) }
    func ideas(at now: Date = at(14)) -> [Offer] { today.ideas(at: now, calendar: berlin).map { .idea($0.id) } }
    func plan(at now: Date) -> Offer? { today.plan(at: now)?.offer }
    func phase(at now: Date) -> TodayState.Plan.Phase? { today.plan(at: now)?.phase(at: now) }
}

/// The question on the way into the apps also offers something for afterwards.
@Suite struct OffersForAfterwardsTests {
    @Test func withoutAListTheThreeIdeasFromToday() {
        #expect(agenda().offers() == agenda().ideas())
    }

    /// To-dos can be big, so a small idea always stays among them.
    @Test func toDosFirstButNeverWithoutAnIdea() {
        let one = agenda("a"), many = agenda("a", "b", "c", "d")
        #expect(one.offers() == [one.toDo(0)] + one.ideas().prefix(2))
        #expect(many.offers() == [many.toDo(0), many.toDo(1), many.ideas()[0]])
    }

    @Test func threeToDosWhereNoIdeaIsLeft() {
        var agenda = agenda("a", "b", "c", "d")
        agenda.changeToday { today in IdeaID.allCases.forEach { today.hide($0) } }
        #expect(agenda.offers() == [agenda.toDo(0), agenda.toDo(1), agenda.toDo(2)])
        agenda.changeToDos { list in list.open.forEach { list.delete($0.id) } }
        #expect(agenda.offers().isEmpty)
    }

    /// Whoever is doing something already can go on with it, also if it stands further down in the list.
    @Test func whatIsUnderWayComesFirst() {
        var agenda = agenda("a", "b", "c", "d")
        agenda.start(agenda.toDo(3), at: at(14))
        #expect(agenda.offers() == [agenda.toDo(3), agenda.toDo(0), agenda.ideas()[0]])
        agenda.start(agenda.toDo(0), at: at(14))
        #expect(agenda.offers() == [agenda.toDo(0), agenda.toDo(1), agenda.ideas()[0]])
        agenda.start(.idea(.dishes), at: at(14))
        #expect(agenda.offers() == [.idea(.dishes), agenda.toDo(0), agenda.toDo(1)])
        // Three hours later nobody is doing it any more.
        #expect(!agenda.offers(at: at(17, 1)).contains(.idea(.dishes)))
    }
}

@Suite struct PlanForAfterwardsTests {
    /// Sets out at 2 PM for `minutes`, with the real rules, so both states have to agree.
    private func setOut(_ agenda: inout Agenda, for offer: Offer?, minutes: Int, from state: BlockingState = .init(), at now: Date = at(14)) throws -> BlockingState {
        let next = try SessionRules.start(minutes: minutes, in: state, at: now, calendar: berlin)
        agenda.planForAfterwards(offer, from: try #require(next.sessionEnd))
        return next
    }

    /// Through the whole session, the break and beyond. The shield asks for the same, a little early.
    @Test(arguments: SessionRules.choices) func itWaitsExactlyAsLongAsTheSession(minutes: Int) throws {
        var agenda = agenda("a")
        let toDo = agenda.toDo(0)
        let state = try setOut(&agenda, for: toDo, minutes: minutes)
        for second in stride(from: 0, through: minutes * 180, by: 7) {
            let now = at(14, 0, second)
            #expect(agenda.plan(at: now) == toDo)
            let status = BlockingPolicy.status(of: state, at: now, calendar: berlin)
            #expect((agenda.phase(at: now) == .later) == status.appsAreOpen, "\(second) s")
        }
        let end = at(14, minutes)
        #expect(agenda.phase(at: end - 1) == .later)
        #expect(agenda.phase(at: end) == .underWay)
        // It counts as long as any other plan, but from the end of the session.
        #expect(agenda.plan(at: end + 3 * 3600 - 1) == toDo)
        #expect(agenda.plan(at: end + 3 * 3600) == nil)
    }

    @Test func afterTheLastSessionOfTheDayToo() throws {
        var agenda = agenda()
        let used = BlockingState(budgetDay: DayKey(at(14), calendar: berlin), budgetUsedMinutes: 15)
        let state = try setOut(&agenda, for: .idea(.hum), minutes: 30, from: used)
        #expect(BlockingPolicy.status(of: state, at: at(14, 30), calendar: berlin) == .limitReached(resetsAt: at(0, day: 11)))
        #expect(agenda.phase(at: at(14, 29)) == .later)
        #expect(agenda.phase(at: at(14, 30)) == .underWay)
    }

    /// Nobody knows when someone comes back after a session. A countdown that runs since then would only be a rush.
    @Test func aCountdownWaitsForTheUser() throws {
        for idea in IdeaCatalog.all {
            var agenda = agenda()
            _ = try setOut(&agenda, for: .idea(idea.id), minutes: 5)
            #expect(agenda.phase(at: at(14, 4)) == .later)
            #expect(agenda.phase(at: at(14, 9)) == (idea.minutes != nil || idea.id.opensToDos ? .ready : .underWay), "\(idea.id)")
            agenda.start(.idea(idea.id), at: at(14, 9))
            #expect(agenda.phase(at: at(14, 9)) == .underWay)
            #expect(agenda.today.plan(at: at(14, 9))?.startedAt == at(14, 9))
        }
    }

    @Test func whoeverIsEarlyCanStartDuringTheSession() throws {
        var agenda = agenda()
        _ = try setOut(&agenda, for: .idea(.tidyUp), minutes: 10)
        agenda.start(.idea(.tidyUp), at: at(14, 3))
        for minute in [3, 9, 10, 25] {
            #expect(agenda.phase(at: at(14, minute)) == .underWay)
            #expect(agenda.today.plan(at: at(14, minute))?.startedAt == at(14, 3))
        }
    }

    @Test func notChoosingChangesNothing() throws {
        var agenda = agenda("a", "b")
        let before = agenda
        _ = try setOut(&agenda, for: nil, minutes: 5)
        #expect(agenda == before)
    }

    /// The question shows what is under way as chosen. Whatever it shows in the end is what counts.
    @Test func whatIsUnderWayMovesOrEnds() throws {
        var agenda = agenda()
        agenda.start(.idea(.tidyUp), at: at(13, 55))
        var left = agenda
        _ = try setOut(&left, for: nil, minutes: 5)
        #expect(left.plan(at: at(14)) == nil)
        // Its countdown must not go on behind the session.
        _ = try setOut(&agenda, for: .idea(.tidyUp), minutes: 5)
        #expect(agenda.phase(at: at(14, 4)) == .later)
        #expect(agenda.phase(at: at(14, 6)) == .ready)
    }

    @Test func aSecondSessionMovesItOnceMore() throws {
        var agenda = agenda("a")
        let toDo = agenda.toDo(0)
        let first = try setOut(&agenda, for: toDo, minutes: 5)
        #expect(agenda.offers(at: at(14, 10)).first == toDo)
        _ = try setOut(&agenda, for: toDo, minutes: 10, from: first, at: at(14, 10))
        #expect(agenda.phase(at: at(14, 19)) == .later)
        #expect(agenda.phase(at: at(14, 20)) == .underWay)
        #expect(agenda.offers(at: at(14, 40)) == [toDo] + agenda.ideas(at: at(14, 40)).prefix(2))
    }

    /// The emergency pass interrupts the break, not the plan.
    @Test func theEmergencyPassLeavesItAlone() throws {
        var agenda = agenda()
        let state = try setOut(&agenda, for: .idea(.dishes), minutes: 5)
        let pass = try SessionRules.useEmergencyPass(in: state, at: at(14, 6), calendar: berlin)
        #expect(BlockingPolicy.status(of: pass, at: at(14, 7), calendar: berlin).appsAreOpen)
        #expect(agenda.phase(at: at(14, 7)) == .underWay)
    }

    @Test func aSessionAcrossMidnight() throws {
        var agenda = agenda()
        _ = try setOut(&agenda, for: .idea(.hum), minutes: 30, at: at(23, 50))
        #expect(agenda.phase(at: at(0, 10, day: 11)) == .later)
        #expect(agenda.phase(at: at(0, 20, day: 11)) == .underWay)
        agenda.finish(at: at(0, 25, day: 11), calendar: berlin)
        #expect(agenda.today.done(at: at(8, day: 11), calendar: berlin) == [.hum])
    }

    /// With the clock set back, the session doesn't run any more. "Afterwards" would never come.
    @Test func aClockThatIsSetBackDoesNotKeepItWaiting() throws {
        var agenda = agenda("a")
        _ = try setOut(&agenda, for: agenda.toDo(0), minutes: 30, at: at(14, day: 12))
        #expect(agenda.plan(at: at(14, day: 12) - 30) != nil)
        #expect(agenda.plan(at: at(14, day: 11)) == nil)
        #expect(agenda.plan(at: at(12, day: 12)) == nil)
        // The one that began already stays, as before.
        agenda.start(agenda.toDo(0), at: at(14, day: 12))
        #expect(agenda.phase(at: at(13, 50, day: 12)) == .underWay)
    }

    @Test func itIsNotOfferedAsAnIdeaMeanwhile() throws {
        var agenda = agenda()
        let idea = agenda.ideas()[0]
        _ = try setOut(&agenda, for: idea, minutes: 5)
        let before = agenda.ideas(at: at(14, 2))
        #expect(!before.contains(idea))
        // Leaving the app asks for new ideas, but behind the plan nobody has seen these.
        agenda.changeToday { $0.showOtherIdeas(at: at(14, 2), calendar: berlin) }
        #expect(agenda.ideas(at: at(14, 2)) == before)
        agenda.changeToday { $0.cancel() }
        #expect(agenda.ideas(at: at(14, 2)).contains(idea))
    }

    /// The list is open during a session as well.
    @Test(arguments: [2, 9]) func writingSomethingDownFinishesTheIdeaThatAsksForIt(minute: Int) throws {
        var agenda = agenda()
        _ = try setOut(&agenda, for: .idea(.writeToDo), minutes: 5)
        #expect(agenda.add("a", at: at(14, minute), calendar: berlin) == .idea(.writeToDo))
        #expect(agenda.plan(at: at(14, minute)) == nil)
    }
}

/// The to-do behind a plan can change at any time.
@Suite struct PlannedToDoTests {
    private func planned(_ end: Date = at(14, 5)) -> Agenda {
        var agenda = agenda("a", "b", "c")
        agenda.planForAfterwards(agenda.toDo(1), from: end)
        return agenda
    }

    @Test func aNewTextCounts() {
        var agenda = planned()
        agenda.changeToDos { $0.rename($0.open[1].id, to: "B") }
        #expect(agenda.plan(at: at(14)) == agenda.toDo(1))
        #expect(agenda.phase(at: at(14)) == .later)
        #expect(agenda.phase(at: at(14, 5)) == .underWay)
    }

    @Test(arguments: [2, 9]) func checkingItOffEndsThePlan(minute: Int) {
        var agenda = planned()
        let id = agenda.toDos.open[1].id
        agenda.check(id, at: at(14, minute))
        #expect(agenda.plan(at: at(14, minute)) == nil)
        // Reopening isn't undoing: someone wants to do it once more, some time.
        agenda.uncheck(id)
        #expect(agenda.plan(at: at(14, minute)) == nil)
    }

    /// Undo means that nothing has happened, whenever it comes.
    @Test(arguments: [2, 9]) func undoingADeletionBringsThePlanBack(minute: Int) {
        var agenda = planned()
        let before = agenda.today
        agenda.changeToDos { $0.delete($0.open[1].id) }
        #expect(agenda.plan(at: at(14, minute)) == nil)
        agenda.changeToDos { $0.delete($0.open[0].id) }
        agenda.changeToDos { $0.undoDelete() }
        #expect(agenda.plan(at: at(14, minute)) == nil)
        agenda.changeToDos { $0.undoDelete() }
        #expect(agenda.today == before)
        // Also for one that was under way without a session.
        agenda.start(agenda.toDo(0), at: at(14, minute))
        let started = agenda.today
        agenda.changeToDos { $0.delete($0.open[0].id); $0.undoDelete() }
        agenda.changeToDos { $0.delete($0.open[0].id) }
        agenda.changeToDos { $0.undoDelete() }
        #expect(agenda.today == started)
    }

    @Test func whatSomeoneChoseSinceThenStays() {
        var agenda = planned()
        agenda.changeToDos { $0.delete($0.open[1].id) }
        var gaveUp = agenda, finished = agenda
        agenda.start(.idea(.dishes), at: at(14, 6))
        agenda.changeToDos { $0.undoDelete() }
        #expect(agenda.plan(at: at(14, 6)) == .idea(.dishes))

        finished.start(.idea(.dishes), at: at(14, 6))
        finished.finish(at: at(14, 7), calendar: berlin)
        finished.changeToDos { $0.undoDelete() }
        #expect(finished.plan(at: at(14, 7)) == nil)

        // Setting out without a plan is a choice too.
        gaveUp.planForAfterwards(nil, from: at(14, 20))
        gaveUp.changeToDos { $0.undoDelete() }
        #expect(gaveUp.plan(at: at(14, 10)) == nil)
    }

    @Test func onceTheDeletionIsFinalThePlanIsGone() {
        var agenda = planned()
        let deleted = agenda.toDos.open[1]
        agenda.changeToDos { $0.delete(deleted.id) }
        agenda.changeToDos { $0.forgetDeleted() }
        #expect(agenda == Agenda(today: agenda.today, toDos: agenda.toDos))
    }

    /// The app reads the state again whenever it becomes active, for example after a look at the notifications. The list
    /// still offers "Undo" then. What was deleted is never stored.
    @Test func readingTheStateAgainKeepsTheWayBack() throws {
        var agenda = planned()
        let before = agenda.today
        agenda.changeToDos { $0.delete($0.open[1].id) }
        let stored = try JSONEncoder().encode(agenda.today)
        #expect(!String(decoding: stored, as: UTF8.self).contains(#""b""#))
        agenda.reload(today: try JSONDecoder().decode(TodayState.self, from: stored), toDos: agenda.toDos)
        agenda.changeToDos { $0.undoDelete() }
        #expect(agenda.today == before)
    }
}

/// The shield is another process, and versions come and go.
@Suite struct StoredPlanTests {
    @Test func theShieldKnowsThePlanAndWhenItBegins() throws {
        let defaults = try #require(UserDefaults(suiteName: "afterwards.\(UUID().uuidString)"))
        var agenda = agenda("a")
        for offer in [.idea(.tidyUp), agenda.toDo(0)] {
            agenda.planForAfterwards(offer, from: at(14, 5))
            TodayStore(defaults: defaults).save(agenda.today)
            let today = TodayStore(defaults: defaults).load()
            #expect(today == agenda.today)
            // In the last seconds of a session the shield may show the break already.
            for now in [at(14, 4, 40), at(14, 5), at(14, 9)] {
                #expect(today.plan(at: now)?.offer == offer)
                #expect(today.plan(at: now)?.phase(at: now) == agenda.phase(at: now))
            }
        }
    }

    /// What version 0.6.0 wrote: every plan had begun.
    @Test func aPlanFromBeforeIsUnderWay() throws {
        let defaults = try #require(UserDefaults(suiteName: "afterwards.\(UUID().uuidString)"))
        let start = at(14).timeIntervalSinceReferenceDate
        for plan in [#""idea":"tidyUp""#, #""toDo":"E3FB1FC1-10E2-4CA2-A1C4-6A00F7EFBD5A","text":"a""#] {
            defaults.set(Data("""
                {"day":"2027-01-10","storedEnergy":1,"storedDone":["dishes"],"storedSeen":["run"],"storedInterests":["sport"],\
                "storedPlan":{\(plan),"startedAt":\(start)}}
                """.utf8), forKey: "todayState.v1")
            let today = TodayStore(defaults: defaults).load()
            #expect(today.plan(at: at(14, 5))?.phase(at: at(14, 5)) == .underWay)
            #expect(today.plan(at: at(14, 5))?.startedAt == at(14))
            #expect(today.interests == [.sport])
        }
    }

    /// Version 0.6.0 reads the same two fields and ignores the rest. For it, the plan just begins a little early.
    @Test func anOlderVersionCanStillReadIt() throws {
        var agenda = agenda()
        func stored() throws -> [String: Any] {
            let fields = try JSONSerialization.jsonObject(with: JSONEncoder().encode(agenda.today)) as? [String: Any]
            return try #require(fields?["storedPlan"] as? [String: Any])
        }
        agenda.planForAfterwards(.idea(.tidyUp), from: at(14, 5))
        #expect(try stored()["idea"] as? String == "tidyUp")
        #expect(try stored()["startedAt"] as? Double == at(14, 5).timeIntervalSinceReferenceDate)
        agenda.start(.idea(.tidyUp), at: at(14, 5))
        #expect(try stored().keys.sorted() == ["idea", "startedAt"])
    }
}
