import SwiftUI

@main
struct AufblickApp: App {
    @State private var blocking = BlockingModel.live()
    @State private var today = TodayModel.live()

    #if DEBUG
    /// During animations, SwiftUI asks for colors on a thread of its own. If one of ours can't be used there, every UI
    /// test should fail at once, and not the app now and then.
    init() {
        let colors = [Theme.brandUnfilled, Theme.secondaryText]
        Task.detached { for color in colors { _ = color.resolve(in: EnvironmentValues()) } }
        OffMain.run()
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootView(blocking: blocking, today: today)
        }
    }
}
