import Foundation

/// The built-in ideas.
public enum IdeaCatalog {
    private static let daytime: Set<DayTime> = [.morning, .afternoon, .evening]
    private static let allDay: Set<DayTime> = daytime.union([.night])

    public static let all: [Idea] = [
        Idea(id: .freshAir, energy: .medium, times: daytime, minutes: 10, symbol: "tree"),
        Idea(id: .pushUps, energy: .medium, times: daytime, symbol: "figure.strengthtraining.traditional"),
        Idea(id: .drinkWater, energy: .low, times: daytime, symbol: "drop"),
        Idea(id: .slowBreaths, energy: .low, times: allDay, symbol: "wind"),
        Idea(id: .goToSleep, energy: .low, times: [.night], hours: 21...30, symbol: "bed.double"),
        Idea(id: .phoneAway, energy: .low, times: [.evening, .night], symbol: "iphone.slash"),
        Idea(id: .writeToDo, energy: .low, times: daytime, minutes: 5, symbol: "pencil"),
        Idea(
            id: .planTomorrow, energy: .medium, times: [.evening, .night], hours: 19...22, minutes: 10,
            symbol: "calendar"
        ),
        Idea(id: .sendMessage, energy: .low, times: daytime, hours: 9...21, symbol: "message"),
        Idea(
            id: .callSomeone, energy: .medium, times: [.afternoon, .evening], hours: 11...20,
            symbol: "phone"
        ),
        Idea(
            id: .makePlans, energy: .high, times: [.afternoon, .evening], hours: 11...20,
            symbol: "person.2"
        ),
        Idea(id: .proudOf, energy: .low, times: [.evening, .night], symbol: "star"),
        Idea(
            id: .threeWins, energy: .medium, times: [.evening, .night], hours: 19...22, minutes: 5,
            symbol: "trophy"
        ),
        Idea(
            id: .personalProject, energy: .high, times: [.morning, .afternoon], hours: 10...18, minutes: 20,
            symbol: "hammer"
        ),
        Idea(id: .workOut, energy: .high, times: allDay, hours: 7...21, minutes: 20, symbol: "dumbbell"),
        Idea(id: .run, energy: .high, times: [.morning, .afternoon], minutes: 30, symbol: "figure.run"),
        Idea(id: .readPages, energy: .medium, times: allDay, minutes: 20, symbol: "book"),
        Idea(id: .readingNote, energy: .medium, times: [.evening, .night], minutes: 10, symbol: "note.text"),
        Idea(
            id: .practiceMusic, energy: .medium, times: allDay, hours: 7...21, minutes: 15,
            symbol: "music.note"
        ),
        Idea(id: .newMusic, energy: .low, times: [.afternoon, .evening], minutes: 15, symbol: "headphones"),
        Idea(id: .techTutorial, energy: .medium, times: allDay, minutes: 15, symbol: "laptopcomputer"),
        Idea(
            id: .cookSomethingNew, energy: .medium, times: allDay, hours: 7...21, minutes: 30,
            symbol: "fork.knife"
        ),
        Idea(id: .cookAbroad, energy: .high, times: [.afternoon, .evening], minutes: 30, symbol: "globe"),
        Idea(id: .createSomething, energy: .medium, times: allDay, minutes: 15, symbol: "paintpalette"),
        Idea(
            id: .sketch, energy: .medium, times: [.afternoon, .evening], minutes: 15,
            symbol: "pencil.and.outline"
        ),
        Idea(id: .timeOutdoors, energy: .medium, times: allDay, hours: 7...21, minutes: 15, symbol: "leaf"),
        Idea(
            id: .photoOutside, energy: .medium, times: [.morning, .afternoon], minutes: 10,
            symbol: "camera"
        ),
        Idea(id: .getTogether, energy: .high, times: daytime, hours: 9...21, symbol: "party.popper"),
        Idea(
            id: .groupActivity, energy: .high, times: [.afternoon, .evening], hours: 9...21,
            symbol: "person.3"
        ),
        Idea(id: .tidyUp, energy: .low, times: daytime, minutes: 10, symbol: "sparkles"),
        Idea(id: .laundry, energy: .low, times: daytime, minutes: 5, symbol: "washer"),
        Idea(id: .dishes, energy: .low, times: daytime, minutes: 10, symbol: "sink"),
        Idea(id: .cleanSurface, energy: .low, times: daytime, minutes: 5, symbol: "bubbles.and.sparkles"),
        Idea(id: .trash, energy: .low, times: daytime, symbol: "trash"),
        Idea(id: .declutter, energy: .medium, times: daytime, minutes: 15, symbol: "archivebox"),
    ]

    public static func idea(_ id: IdeaID) -> Idea? {
        all.first { $0.id == id }
    }

    /// Everything that suits this hour and takes no more energy than the user has. `nil` means no filter.
    public static func fitting(hour: Int, energy: Energy?) -> [Idea] {
        all.filter { $0.fits(hour: hour) && $0.energy.rawValue <= (energy ?? .high).rawValue }
    }
}
