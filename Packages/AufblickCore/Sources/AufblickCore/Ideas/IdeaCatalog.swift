import Foundation

/// The built-in ideas.
public enum IdeaCatalog {
    private static let daytime: Set<DayTime> = [.morning, .afternoon, .evening]
    private static let allDay: Set<DayTime> = daytime.union([.night])

    public static let all: [Idea] = [
        Idea(id: .freshAir, energy: .medium, times: daytime, minutes: 10, interest: .nature, symbol: "tree"),
        Idea(id: .pushUps, energy: .medium, times: daytime, interest: .sport, symbol: "figure.core.training"),
        Idea(id: .drinkWater, energy: .low, times: daytime, symbol: "drop"),
        Idea(id: .slowBreaths, energy: .low, times: allDay, symbol: "wind"),
        Idea(id: .goToSleep, energy: .low, times: [.night], hours: 21...30, symbol: "bed.double"),
        Idea(id: .phoneAway, energy: .low, times: [.evening, .night], symbol: "iphone.slash"),
        Idea(id: .writeToDo, energy: .low, times: daytime, symbol: "pencil"),
        Idea(id: .planTomorrow, energy: .medium, times: [.evening, .night], hours: 19...22, symbol: "calendar"),
        Idea(id: .sendMessage, energy: .low, times: daytime, hours: 9...21, interest: .social, symbol: "message"),
        Idea(
            id: .callSomeone, energy: .medium, times: [.afternoon, .evening], hours: 11...20,
            interest: .social, symbol: "phone"
        ),
        Idea(
            id: .makePlans, energy: .high, times: [.afternoon, .evening], hours: 11...20,
            interest: .social, symbol: "person.2"
        ),
        Idea(id: .proudOf, energy: .low, times: [.evening, .night], symbol: "star"),
        Idea(id: .threeWins, energy: .medium, times: [.evening, .night], hours: 19...22, symbol: "trophy"),
        Idea(
            id: .personalProject, energy: .high, times: [.morning, .afternoon], hours: 10...18, minutes: 20,
            interest: .technology, symbol: "hammer"
        ),
        Idea(
            id: .workOut, energy: .high, times: allDay, hours: 7...21, minutes: 20, interest: .sport, symbol: "dumbbell"
        ),
        Idea(id: .run, energy: .high, times: [.morning, .afternoon], interest: .sport, symbol: "figure.run"),
        Idea(id: .readPages, energy: .medium, times: allDay, interest: .reading, symbol: "book"),
        Idea(id: .readingNote, energy: .medium, times: [.evening, .night], interest: .reading, symbol: "note.text"),
        Idea(
            id: .practiceMusic, energy: .medium, times: allDay, hours: 7...21, minutes: 15,
            interest: .music, symbol: "music.note"
        ),
        Idea(id: .newMusic, energy: .low, times: [.afternoon, .evening], interest: .music, symbol: "headphones"),
        Idea(id: .techTutorial, energy: .medium, times: allDay, interest: .technology, symbol: "laptopcomputer"),
        Idea(
            id: .cookSomethingNew, energy: .medium, times: allDay, hours: 7...21,
            interest: .cooking, symbol: "fork.knife"
        ),
        Idea(id: .cookAbroad, energy: .high, times: [.afternoon, .evening], interest: .cooking, symbol: "globe"),
        Idea(id: .createSomething, energy: .medium, times: allDay, minutes: 15, interest: .art, symbol: "paintpalette"),
        Idea(id: .sketch, energy: .medium, times: [.afternoon, .evening], interest: .art, symbol: "pencil.and.outline"),
        Idea(id: .timeOutdoors, energy: .medium, times: allDay, hours: 7...21, interest: .nature, symbol: "leaf"),
        Idea(id: .photoOutside, energy: .medium, times: [.morning, .afternoon], interest: .nature, symbol: "camera"),
        Idea(id: .getTogether, energy: .high, times: daytime, hours: 9...21, interest: .social, symbol: "party.popper"),
        Idea(
            id: .groupActivity, energy: .high, times: [.afternoon, .evening], hours: 9...21,
            interest: .social, symbol: "person.3"
        ),
        Idea(id: .tidyUp, energy: .low, times: daytime, minutes: 10, interest: .household, symbol: "sparkles"),
        Idea(id: .laundry, energy: .low, times: daytime, interest: .household, symbol: "washer"),
        Idea(id: .dishes, energy: .low, times: daytime, interest: .household, symbol: "sink"),
        Idea(id: .cleanSurface, energy: .low, times: daytime, interest: .household, symbol: "bubbles.and.sparkles"),
        Idea(id: .trash, energy: .low, times: daytime, interest: .household, symbol: "trash"),
        Idea(id: .declutter, energy: .medium, times: daytime, interest: .household, symbol: "archivebox"),
    ] + forTiredPeople

    /// Tiny, right where someone is and without preparing anything, so that nobody finds their interests only on good days.
    /// What fits late at night works in the dark, makes no noise and doesn't lead outside.
    private static let forTiredPeople: [Idea] = [
        Idea(id: .stretch, energy: .low, times: allDay, interest: .sport, symbol: "figure.flexibility"),
        Idea(id: .balance, energy: .low, times: daytime, interest: .sport, symbol: "figure.yoga"),
        Idea(id: .hum, energy: .low, times: allDay, interest: .music, symbol: "music.quarternote.3"),
        Idea(id: .randomPage, energy: .low, times: allDay, hours: 7...22, interest: .reading, symbol: "book.pages"),
        Idea(id: .childhoodStory, energy: .low, times: [.evening, .night], interest: .reading, symbol: "teddybear"),
        Idea(id: .lookFar, energy: .low, times: daytime, interest: .nature, symbol: "binoculars"),
        Idea(id: .listenOutside, energy: .low, times: allDay, interest: .nature, symbol: "ear"),
        Idea(id: .deleteApp, energy: .low, times: allDay, hours: 7...22, interest: .technology, symbol: "xmark.app"),
        Idea(id: .howItWorks, energy: .low, times: allDay, interest: .technology, symbol: "lightbulb"),
        Idea(id: .smellSpices, energy: .low, times: allDay, hours: 7...21, interest: .cooking, symbol: "nose"),
        Idea(id: .inventPizza, energy: .low, times: [.afternoon, .evening, .night], interest: .cooking, symbol: "oven"),
        Idea(id: .shadesOfBlue, energy: .low, times: daytime, interest: .art, symbol: "swatchpalette"),
        Idea(id: .palmDrawing, energy: .low, times: [.evening, .night], interest: .art, symbol: "hand.draw"),
    ]

    public static func idea(_ id: IdeaID) -> Idea? {
        all.first { $0.id == id }
    }

    /// Everything that suits this hour and takes no more energy than the user has. `nil` means no filter.
    public static func fitting(hour: Int, energy: Energy?) -> [Idea] {
        all.filter { $0.fits(hour: hour) && $0.energy.rawValue <= (energy ?? .high).rawValue }
    }
}
