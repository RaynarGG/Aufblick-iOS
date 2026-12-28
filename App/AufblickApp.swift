import SwiftUI

@main
struct AufblickApp: App {
    @State private var blocking = BlockingModel.live()
    @State private var today = TodayModel.live()

    #if DEBUG
    init() { OffMain.run() }
    #endif

    var body: some Scene {
        WindowGroup {
            RootView(blocking: blocking, today: today)
        }
    }
}
