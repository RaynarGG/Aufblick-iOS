import Foundation
import Testing
@testable import AufblickCore

/// Who sees the introduction, where it goes on, and when it's over for good.
@Suite struct OnboardingPagesTests {
    @Test func leadsFromTheRuleToTheInterestsToTheApps() {
        var onboarding = Onboarding()
        #expect(onboarding.page == .rule)
        onboarding.goOn(from: .rule)
        #expect(onboarding.page == .interests)
        onboarding.goOn(from: .interests)
        #expect(onboarding.page == .apps)
        #expect(!onboarding.isDone)
    }

    /// While the next page moves in, the button of the last one can still be tapped.
    @Test func aSecondTapDoesNotSkipAPage() {
        var onboarding = Onboarding()
        onboarding.goOn(from: .rule)
        onboarding.goOn(from: .rule)
        #expect(onboarding.page == .interests)
        onboarding.goOn(from: .apps)
        #expect(onboarding.page == .interests)
        #expect(!onboarding.isDone)
    }

    /// Nobody has to choose apps or give a permission.
    @Test func goingOnFromTheLastPageEndsIt() {
        var onboarding = Onboarding()
        Onboarding.Page.allCases.forEach { onboarding.goOn(from: $0) }
        #expect(onboarding.isDone)
    }

    @Test(arguments: Onboarding.Page.allCases) func canBeSkippedOnEveryPage(page: Onboarding.Page) {
        var onboarding = Onboarding()
        Onboarding.Page.allCases.prefix { $0 != page }.forEach { onboarding.goOn(from: $0) }
        onboarding.finish()
        #expect(onboarding.isDone)
    }

    @Test func nothingLeadsBackIntoItOnceItIsDone() {
        var onboarding = Onboarding()
        onboarding.finish()
        let done = onboarding
        onboarding.goOn(from: .rule)
        onboarding.path = [.interests]
        onboarding.protectedAppsChanged(count: 0)
        #expect(onboarding == done)
    }

    /// The way back belongs to the system's navigation, which only knows the pages that lie on top of the first one.
    @Test func thePathIsTheWayToThePage() {
        var onboarding = Onboarding()
        #expect(onboarding.path == [])
        onboarding.goOn(from: .rule)
        onboarding.goOn(from: .interests)
        #expect(onboarding.path == [.interests, .apps])
        onboarding.path = [.interests]
        #expect(onboarding.page == .interests)
        onboarding.path = []
        #expect(onboarding.page == .rule)
    }

    /// Choosing apps is what the last page is for. Closing the picker without any changes nothing.
    @Test func choosingAppsEndsIt() {
        var onboarding = Onboarding()
        onboarding.goOn(from: .rule)
        onboarding.goOn(from: .interests)
        onboarding.protectedAppsChanged(count: 0)
        #expect(!onboarding.isDone)
        onboarding.protectedAppsChanged(count: 1)
        #expect(onboarding.isDone)
    }
}

@Suite struct OnboardingStoreTests {
    private let defaults: UserDefaults
    private let store: OnboardingStore
    private let noFile = FileManager.default.temporaryDirectory.appending(path: "none-\(UUID().uuidString)")

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "onboarding.\(UUID().uuidString)"))
        store = OnboardingStore(defaults: defaults)
    }

    /// As the app does it at every start.
    private func start() -> Onboarding { store.begin(files: [noFile]) }

    @Test func aNewIPhoneStartsWithTheFirstPage() {
        #expect(start() == Onboarding())
        #expect(!start().isDone)
    }

    // MARK: Closing the app in the middle

    /// Using the app leaves the same traces that tell who had it before. They don't count once the introduction has begun.
    @Test func goesOnWhereSomeoneClosedTheApp() {
        var onboarding = start()
        onboarding.goOn(from: .rule)
        store.save(onboarding)
        var today = TodayState()
        today.toggle(.music)
        TodayStore(defaults: defaults).save(today)
        BlockingStateStore(defaults: defaults).save(BlockingState())
        #expect(start().page == .interests)
        #expect(!start().isDone)
        #expect(TodayStore(defaults: defaults).load().interests == [.music])
    }

    /// Whoever closes the app on the very first page has changed nothing, so the start itself has to be remembered.
    @Test func closingItOnTheFirstPageDoesNotSkipTheRest() {
        _ = start()
        TodayStore(defaults: defaults).save(TodayState())
        #expect(start() == Onboarding())
    }

    @Test func neverComesBack() {
        var onboarding = start()
        onboarding.finish()
        store.save(onboarding)
        #expect(start().isDone)
        // Not even without anything else, for example once all apps are off the list again.
        #expect(start().isDone)
    }

    // MARK: Updating from a version without an introduction

    /// The names under which 0.7.0 stored things. If one of them changes, someone's data is gone.
    @Test(arguments: ["protectedApps.v1", "todayState.v1", "blockingState.v1", "reach.v1"])
    func whoeverHasUsedAufblickNeverSeesIt(key: String) {
        defaults.set(Data("{}".utf8), forKey: key)
        #expect(start().isDone)
        #expect(start().isDone)
    }

    /// Before the first unlock, stored data may only look empty, and nobody should write over what can't be read. So the
    /// list alone has to be enough, and nothing is saved.
    @Test(arguments: [true, false]) func earlierUseIsNotWrittenDown(canReadDefaults: Bool) throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "list-\(UUID().uuidString)")
        try Data().write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        if canReadDefaults { TodayStore(defaults: defaults).save(TodayState()) }
        let before = Set(defaults.dictionaryRepresentation().keys)
        #expect(store.begin(files: [noFile, file]).isDone)
        #expect(defaults.object(forKey: "onboarding.v1") == nil)
        #expect(Set(defaults.dictionaryRepresentation().keys) == before)
    }

    /// Damaged data is a trace, too.
    @Test func unreadableDataCounts() {
        defaults.set(Data([0xFF]), forKey: "todayState.v1")
        #expect(start().isDone)
    }

    /// Whoever only wrote to-dos has them in a file.
    @Test func aListCounts() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "list-\(UUID().uuidString)")
        try Data().write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(store.begin(files: [noFile, file]).isDone)
    }

    /// Byte for byte, with what 0.7.0 really writes.
    @Test func anUpdateLosesNothing() throws {
        var today = TodayState()
        today.toggle(.sport)
        today.toggle(.cooking)
        today.hide(.dishes)
        TodayStore(defaults: defaults).save(today)
        let blocking = BlockingState(dailyBudgetMinutes: 60, budgetUsedMinutes: 20, lastChosenMinutes: 10)
        BlockingStateStore(defaults: defaults).save(blocking)
        let apps = Data(#"{"applicationTokens":["a token"]}"#.utf8)
        defaults.set(apps, forKey: "protectedApps.v1")
        let file = FileManager.default.temporaryDirectory.appending(path: "list-\(UUID().uuidString)")
        try Data("to-dos".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let keys = ["todayState.v1", "blockingState.v1", "protectedApps.v1"]
        let before = keys.map { defaults.data(forKey: $0) }

        #expect(store.begin(files: [noFile, file]).isDone)
        #expect(keys.map { defaults.data(forKey: $0) } == before)
        #expect(TodayStore(defaults: defaults).load() == today)
        #expect(BlockingStateStore(defaults: defaults).load() == blocking)
        #expect(try Data(contentsOf: file) == Data("to-dos".utf8))
    }

    // MARK: Other versions

    @Test func aPageFromALaterVersionStartsAnew() {
        defaults.set(Data(#"{"page":"widgets","isDone":false}"#.utf8), forKey: "onboarding.v1")
        #expect(start() == Onboarding())
    }

    @Test func aLaterVersionWithOtherPagesStillKnowsThatItIsDone() {
        defaults.set(Data(#"{"page":"widgets","isDone":true}"#.utf8), forKey: "onboarding.v1")
        #expect(start().isDone)
    }
}
