import SwiftUI

@main
struct AufblickApp: App {
    @State private var focus = FocusModel.live()

    var body: some Scene {
        WindowGroup {
            FocusView(model: focus)
        }
    }
}
