import SwiftUI

@main
struct AufblickApp: App {
    @State private var onboarding: OnboardingModel
    @State private var blocking: BlockingModel
    @State private var today: TodayModel

    init() {
        // The introduction comes first, because the others leave traces that make a new user look like an earlier one.
        _onboarding = State(initialValue: .live())
        _blocking = State(initialValue: .live())
        _today = State(initialValue: .live())
    }

    var body: some Scene {
        WindowGroup {
            RootView(onboarding: onboarding, blocking: blocking, today: today).debugSize()
        }
    }
}
