import AufblickCore
import FamilyControls
import SwiftUI

/// Icon and name of what someone reached for. iOS draws both, so Aufblick never learns the name.
///
/// It always stands on its own, next to a text that works without it: its font and color can't be set, it doesn't
/// follow a color scheme that the app forces, and for a token that iOS doesn't know it may stay empty.
struct ReachedLabel: View {
    let reach: Reach

    var body: some View {
        switch ReachedItem(reach) {
        case .app(let token): Label(token)
        case .website(let token): Label(token)
        case .category(let token): Label(token)
        case nil:
            #if DEBUG
            DebugReachedLabel()
            #else
            EmptyView()
            #endif
        }
    }
}
