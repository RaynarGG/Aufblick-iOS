import Foundation

/// Every idea the app can offer. The raw value is stored, so don't rename cases.
public enum IdeaID: String, CaseIterable, Codable, Sendable {
    case freshAir
    case pushUps
    case drinkWater
    case slowBreaths
    case goToSleep
    case phoneAway
    case writeToDo
    case planTomorrow
    case sendMessage
    case callSomeone
    case makePlans
    case proudOf
    case threeWins
    case personalProject
    case workOut
    case run
    case readPages
    case readingNote
    case practiceMusic
    case newMusic
    case techTutorial
    case cookSomethingNew
    case cookAbroad
    case createSomething
    case sketch
    case timeOutdoors
    case photoOutside
    case getTogether
    case groupActivity
    case tidyUp
    case laundry
    case dishes
    case cleanSurface
    case trash
    case declutter
    case stretch
    case balance
    case hum
    case randomPage
    case childhoodStory
    case lookFar
    case listenOutside
    case deleteApp
    case howItWorks
    case smellSpices
    case inventPizza
    case shadesOfBlue
    case palmDrawing

    /// These ask the user to write something down, so they lead to the list. Writing finishes them.
    public var opensToDos: Bool { self == .writeToDo || self == .planTomorrow }
}

/// What someone likes to spend time on. The raw value is stored, so don't rename cases.
public enum Interest: String, CaseIterable, Codable, Sendable {
    case sport, music, reading, nature, technology, cooking, art, social, household
}

/// How much energy the user has, or an idea asks for.
public enum Energy: Int, CaseIterable, Codable, Sendable {
    case low, medium, high
}

/// The part of the day. Night runs across midnight.
public enum DayTime: CaseIterable, Sendable {
    case morning, afternoon, evening, night

    /// - Parameter hour: The local hour, 0 to 23.
    public init(hour: Int) {
        self = switch hour {
        case 7..<11: .morning
        case 11..<17: .afternoon
        case 17..<20: .evening
        default: .night
        }
    }
}

/// Something to do instead of opening an app. Its texts live in the app's string catalog.
public struct Idea: Identifiable, Hashable, Sendable {
    public let id: IdeaID
    public let energy: Energy
    public let times: Set<DayTime>
    /// Narrows `times` to these hours, both ends included. Values from 24 on are after midnight,
    /// so `21...30` lasts from 21:00 until 06:59.
    public let hours: ClosedRange<Int>?
    /// Starts a countdown. Only set if the title names this duration, so nobody gets rushed by surprise.
    public let minutes: Int?
    /// `nil` for what does everyone good.
    public let interest: Interest?
    /// SF Symbol name.
    public let symbol: String

    public init(
        id: IdeaID, energy: Energy, times: Set<DayTime>,
        hours: ClosedRange<Int>? = nil, minutes: Int? = nil,
        interest: Interest? = nil, symbol: String
    ) {
        self.id = id
        self.energy = energy
        self.times = times
        self.hours = hours
        self.minutes = minutes
        self.interest = interest
        self.symbol = symbol
    }

    func fits(hour: Int) -> Bool {
        guard times.contains(DayTime(hour: hour)) else { return false }
        guard let hours else { return true }
        return hours.contains(hour) || hours.contains(hour + 24)
    }
}
