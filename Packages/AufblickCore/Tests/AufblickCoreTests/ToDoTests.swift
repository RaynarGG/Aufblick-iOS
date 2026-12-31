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

private func list(_ texts: String...) -> ToDoList {
    var list = ToDoList()
    for (index, text) in texts.enumerated() { list.add(text, at: at(8, index)) }
    return list
}

private extension ToDoList {
    var openTexts: [String] { open.map(\.text) }
    var doneTexts: [String] { done.map(\.text) }
    func id(_ text: String) -> ToDo.ID { items.first { $0.text == text }!.id }
}

@Suite struct AddingToDosTests {
    @Test func newOnesGoToTheBottom() {
        #expect(list("a", "b", "c").openTexts == ["a", "b", "c"])
    }

    @Test func theBottomIsBelowTheFinishedOnesToo() {
        var list = list("a", "b")
        list.check(list.id("b"), at: at(9))
        list.add("c", at: at(10))
        list.uncheck(list.id("b"))
        #expect(list.openTexts == ["a", "b", "c"])
    }

    @Test func blankTextAddsNothing() {
        #expect(list("", "  ", "\n \n").items.isEmpty)
    }

    @Test func spaceAroundTheTextIsCutOff() {
        #expect(list("  Call Mum \n").openTexts == ["Call Mum"])
    }

    @Test func aPastedListBecomesOneToDoPerLine() {
        #expect(list("Milk\n\n  Eggs\r\nBread").openTexts == ["Milk", "Eggs", "Bread"])
    }

    /// Copied text often brings such characters along. A row of them would look empty.
    @Test(arguments: ["\u{200B}", "\u{FEFF}", "\u{2060}", "\u{00AD}", "\u{200E}", " \u{FEFF}\n\u{00A0}\u{200E} "])
    func invisibleTextIsBlank(_ text: String) {
        var list = list("a")
        let before = list
        list.add(text, at: at(9))
        list.rename(list.id("a"), to: text)
        #expect(list == before)
    }

    /// Such characters also hold emoji together, so text around them stays as it is.
    @Test func otherwiseInvisibleCharactersStay() {
        #expect(list("👨‍👩‍👧‍👦", "Do\u{00AD}nau").openTexts == ["👨‍👩‍👧‍👦", "Do\u{00AD}nau"])
    }
}

/// In a field that can grow, Return writes a new line where the cursor is, just like pasting a list does.
@Suite struct TypedReturnTests {
    @Test(arguments: [
        ("Buy milk", "Buy milk\n"),
        ("Buy milk", "Buy mi\nlk"),
        ("Buy milk", "Buy\n milk"),
        ("Buy milk", "\nBuy milk"),
        ("Buy milk", "Buy mi\r\nlk"),
        // With a selected word, Return would replace it.
        ("Buy milk", "Buy \n"),
        ("Buy milk", "\n"),
        ("a a a", "a\n a a"),
        ("", "\n"),
    ]) func leavesTheTextAsItWas(old: String, new: String) {
        #expect(TypedReturn.text(from: old, to: new) == old)
    }

    /// The keyboard corrects the last word in the same step.
    @Test(arguments: [
        ("Water teh", "Water the\n", "Water the"),
        ("Water teh plants", "Water the\n plants", "Water the plants"),
        ("Dont forget", "Don't\n forget", "Don't forget"),
        ("Call Ben tomorro at 9", "Call Ben tomorrow\n at 9", "Call Ben tomorrow at 9"),
        ("alot to do", "a lot\n to do", "a lot to do"),
    ]) func keepsTheCorrectionOfTheKeyboard(old: String, new: String, text: String) {
        #expect(TypedReturn.text(from: old, to: new) == text)
    }

    @Test(arguments: [
        ("", "Milk\nEggs"),
        ("", "Milk\nEggs\n"),
        ("Buy ", "Buy milk\neggs\nbread"),
        ("Eggs", "Milk\nEggs"),
        ("Eggs", "Eggs\nEggs"),
        ("Buy eggs", "Buy milk\nbread eggs"),
        ("Milk", "Milk\n\nEggs"),
    ]) func aPastedListIsSomethingElse(old: String, new: String) {
        #expect(TypedReturn.text(from: old, to: new) == nil)
    }
}

/// The cases of Android's `ToDoOrderTest`: dragging is easy to get wrong by one.
@Suite struct ReorderingToDosTests {
    @Test func movingDownLandsExactlyThere() {
        var list = list("a", "b", "c", "d")
        list.move(from: 0, to: 2)
        #expect(list.openTexts == ["b", "c", "a", "d"])
    }

    @Test func movingUpLandsExactlyThere() {
        var list = list("a", "b", "c", "d")
        list.move(from: 3, to: 1)
        #expect(list.openTexts == ["a", "d", "b", "c"])
    }

    @Test func firstAndLastPlaceCanBeReached() {
        var up = list("a", "b", "c", "d")
        up.move(from: 3, to: 0)
        #expect(up.openTexts == ["d", "a", "b", "c"])
        var down = list("a", "b", "c", "d")
        down.move(from: 0, to: 3)
        #expect(down.openTexts == ["b", "c", "d", "a"])
    }

    /// An unchanged list must stay equal, because that's how the app knows it needn't save.
    @Test(arguments: [(2, 2), (-1, 1), (1, 9), (1, 4)]) func movingNowhereChangesNothing(from: Int, to: Int) {
        var list = list("a", "b", "c", "d")
        let before = list
        list.move(from: from, to: to)
        #expect(list == before)
    }

    @Test func anEmptyListCannotBeReordered() {
        var list = ToDoList()
        list.move(from: 0, to: 0)
        list.move(fromOffsets: [0], toOffset: 1)
        #expect(list == ToDoList())
    }

    /// SwiftUI counts the target before the row is taken out, so moving down is off by one.
    @Test func understandsTheOffsetsOfSwiftUI() {
        var down = list("a", "b", "c", "d")
        down.move(fromOffsets: [0], toOffset: 3)
        #expect(down.openTexts == ["b", "c", "a", "d"])
        var toTheEnd = list("a", "b", "c", "d")
        toTheEnd.move(fromOffsets: [1], toOffset: 4)
        #expect(toTheEnd.openTexts == ["a", "c", "d", "b"])
        var up = list("a", "b", "c", "d")
        up.move(fromOffsets: [3], toOffset: 1)
        #expect(up.openTexts == ["a", "d", "b", "c"])
        var nowhere = list("a", "b", "c", "d")
        nowhere.move(fromOffsets: [1], toOffset: 2)
        #expect(nowhere.openTexts == ["a", "b", "c", "d"])
    }

    /// For VoiceOver, which moves one step at a time.
    @Test func movesStepByStep() {
        var list = list("a", "b", "c")
        list.move(list.id("a"), by: 1)
        #expect(list.openTexts == ["b", "a", "c"])
        list.move(list.id("c"), by: -1)
        #expect(list.openTexts == ["b", "c", "a"])
        list.move(list.id("b"), by: -1)
        list.move(list.id("a"), by: 1)
        #expect(list.openTexts == ["b", "c", "a"])
    }

    /// VoiceOver says it after a move.
    @Test func everyOpenOneHasAPlace() {
        var list = list("a", "b", "c")
        let a = list.id("a"), b = list.id("b"), c = list.id("c")
        #expect([a, b, c].map(list.place) == [1, 2, 3])
        list.move(c, by: -1)
        #expect([a, b, c].map(list.place) == [1, 3, 2])
        list.check(a, at: at(9))
        #expect([a, b, c].map(list.place) == [nil, 2, 1])
    }

    @Test func finishedOnesDoNotCountAsPlaces() {
        var list = list("a", "b", "c", "d")
        list.check(list.id("b"), at: at(9))
        list.move(from: 2, to: 1)
        #expect(list.openTexts == ["a", "d", "c"])
        #expect(list.doneTexts == ["b"])
    }

    /// The database hands them back in any order.
    @Test func theOrderSurvivesBeingStored() {
        var list = list("a", "b", "c", "d")
        list.move(from: 3, to: 0)
        list.check(list.id("b"), at: at(9))
        #expect(ToDoList(items: list.items.reversed()) == list)
        #expect(ToDoList(items: list.items.reversed()).openTexts == ["d", "a", "c"])
    }

    @Test func newOnesStayAtTheBottomAfterMoving() {
        var list = list("a", "b", "c")
        list.move(from: 0, to: 2)
        list.add("d", at: at(9))
        #expect(list.openTexts == ["b", "c", "a", "d"])
    }
}

@Suite struct CheckingOffToDosTests {
    @Test func theLatestSuccessIsOnTop() {
        var list = list("a", "b", "c")
        list.check(list.id("c"), at: at(9))
        list.check(list.id("a"), at: at(10))
        #expect(list.openTexts == ["b"])
        #expect(list.doneTexts == ["a", "c"])
    }

    @Test func reopeningPutsItBackInItsPlace() {
        var list = list("a", "b", "c")
        let before = list
        list.check(list.id("b"), at: at(9))
        list.uncheck(list.id("b"))
        #expect(list == before)
    }

    @Test func checkingTwiceKeepsTheFirstTime() {
        var list = list("a")
        list.check(list.id("a"), at: at(9))
        list.check(list.id("a"), at: at(20))
        #expect(list.done[0].doneAt == at(9))
    }

    @Test func countsWhatWasFinishedToday() {
        var list = list("a", "b", "c")
        list.check(list.id("a"), at: at(23, 59))
        list.check(list.id("b"), at: at(0, 1, day: 11))
        #expect(list.doneCount(at: at(12, day: 11), calendar: berlin) == 1)
        #expect(list.doneCount(at: at(12, day: 12), calendar: berlin) == 0)
    }
}

@Suite struct ChangingToDosTests {
    @Test func renaming() {
        var list = list("a", "b")
        list.rename(list.id("a"), to: " Call\nMum ")
        #expect(list.openTexts == ["Call Mum", "b"])
    }

    /// Clearing the text by accident must not wipe the to-do.
    @Test func aBlankNameKeepsTheOldOne() {
        var list = list("a")
        let before = list
        list.rename(list.id("a"), to: "  ")
        #expect(list == before)
    }

    @Test func unknownToDosAreIgnored() {
        var list = list("a")
        let before = list
        list.rename(UUID(), to: "b"); list.check(UUID(), at: at(9)); list.uncheck(UUID())
        list.move(UUID(), by: 1); list.delete(UUID())
        #expect(list == before)
        #expect(!list.canUndoDelete)
    }
}

@Suite struct UndoingADeletionTests {
    @Test func bringsItBackToItsPlace() {
        var list = list("a", "b", "c")
        list.delete(list.id("b"))
        #expect(list.openTexts == ["a", "c"])
        #expect(list.canUndoDelete)
        list.undoDelete()
        #expect(list == AufblickCoreTests.list("a", "b", "c", like: list))
        #expect(!list.canUndoDelete)
    }

    @Test func severalComeBackOneByOneTheLastFirst() {
        var list = list("a", "b", "c")
        list.delete(list.id("a")); list.delete(list.id("c"))
        list.undoDelete()
        #expect(list.openTexts == ["b", "c"])
        list.undoDelete()
        #expect(list.openTexts == ["a", "b", "c"])
    }

    @Test func worksAfterOtherChanges() {
        var list = list("a", "b", "c")
        list.delete(list.id("c"))
        list.add("d", at: at(9))
        list.check(list.id("a"), at: at(9))
        list.undoDelete()
        #expect(list.openTexts == ["b", "c", "d"])
    }

    /// The new one took the place of the deleted one, so two of them share it for a while.
    @Test func afterwardsEverythingCanStillBeMoved() {
        var list = list("a", "b")
        list.delete(list.id("b"))
        list.add("c", at: at(9))
        list.undoDelete()
        #expect(list.openTexts == ["a", "b", "c"])
        list.move(from: 2, to: 1)
        #expect(list.openTexts == ["a", "c", "b"])
        list.move(from: 0, to: 2)
        #expect(list.openTexts == ["c", "b", "a"])
    }

    @Test func aFinishedOneStaysFinished() {
        var list = list("a")
        list.check(list.id("a"), at: at(9))
        list.delete(list.id("a"))
        list.undoDelete()
        #expect(list.doneTexts == ["a"])
        #expect(list.open.isEmpty)
    }

    @Test func canBeForgotten() {
        var list = list("a", "b")
        list.delete(list.id("a"))
        list.forgetDeleted()
        #expect(!list.canUndoDelete)
        list.undoDelete()
        #expect(list.openTexts == ["b"])
    }
}

@Suite struct ToDosWithTheSameTimeTests {
    /// Everything in a pasted list has the same time, and an undone deletion can lead to the same position.
    @Test func theOrderSurvivesARestart() {
        // The ids decide, and they are random.
        for _ in 0..<20 {
            var list = list("a\nb\nc")
            list.delete(list.id("a"))
            list.move(from: 1, to: 0)
            list.undoDelete()
            #expect(ToDoList(items: list.items.reversed()).openTexts == list.openTexts)
        }
    }

    @Test func randomChangesNeverMixUpTheOrder() {
        for seed in 0..<200 {
            var random = SplitMix(state: UInt64(seed))
            var list = ToDoList()
            for minute in 0..<40 {
                let toDo = list.items.randomElement(using: &random)
                switch Int.random(in: 0..<7, using: &random) {
                case 0, 1: list.add((0..<Int.random(in: 1...3, using: &random)).map { "\(minute).\($0)" }.joined(separator: "\n"), at: at(8, minute))
                case 2: if let toDo { list.check(toDo.id, at: at(8, minute)) }
                case 3: if let toDo { list.uncheck(toDo.id) }
                case 4: if let toDo { list.delete(toDo.id) }
                case 5: list.undoDelete()
                default: if let toDo { list.move(toDo.id, by: Int.random(in: -3...3, using: &random)) }
                }
                #expect(ToDoList(items: list.items.shuffled(using: &random)).items == list.items, "restart, seed \(seed)")
                guard let deleted = list.items.randomElement(using: &random) else { continue }
                var undone = list
                undone.delete(deleted.id)
                undone.undoDelete()
                #expect(undone.items == list.items, "undo, seed \(seed)")
            }
        }
    }
}

/// For a while the list couldn't be read, and the user went on writing.
@Suite struct FindingTheListAgainTests {
    @Test func whatWasWrittenMeanwhileComesAfterIt() {
        var stored = list("a", "b", "c")
        stored.move(from: 2, to: 0)
        stored.check(stored.id("a"), at: at(9))
        var list = list("d", "e")
        list.move(from: 1, to: 0)
        list.check(list.id("d"), at: at(10))
        list.putFirst(stored.items.reversed())
        #expect(list.openTexts == ["c", "b", "e"])
        #expect(list.doneTexts == ["d", "a"])
        #expect(ToDoList(items: list.items.reversed()) == list)
        // Nothing of the stored list may change, or saving would damage it.
        #expect(Array(list.items.prefix(3)) == stored.items)
        #expect(Set(list.items.map(\.position)).count == 5)
    }

    @Test func nothingWrittenLeavesItAsItWas() {
        let stored = list("a", "b")
        var list = ToDoList()
        list.putFirst(stored.items)
        #expect(list == stored)
    }

    @Test func anEmptyListChangesNothing() {
        var list = list("a", "b")
        let before = list
        list.putFirst([])
        #expect(list == before)
    }

    @Test func aDeletionCanStillBeUndoneInItsPlace() {
        var list = list("c", "d", "e")
        list.delete(list.id("d"))
        list.putFirst(AufblickCoreTests.list("a", "b").items)
        list.undoDelete()
        #expect(list.openTexts == ["a", "b", "c", "d", "e"])
    }
}

/// Random, but the same in every run.
struct SplitMix: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// The same texts with the ids of `other`, because every new to-do gets its own.
private func list(_ texts: String..., like other: ToDoList) -> ToDoList {
    ToDoList(items: texts.enumerated().map { index, text in
        ToDo(id: other.items.first { $0.text == text }?.id ?? UUID(), text: text, position: index, createdAt: at(8, index))
    })
}
