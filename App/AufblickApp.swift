import SwiftUI

@main
struct AufblickApp: App {
    @State private var blocking = BlockingModel.live()
    @State private var today = TodayModel.live()

    var body: some Scene {
        WindowGroup {
            TodayView(blocking: blocking, today: today)
        }
    }
}
