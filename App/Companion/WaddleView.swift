import SwiftUI

/// Waddle, the companion. The artwork also exists sad, exhausted and glued to a phone. Those poses stay
/// out of the app on purpose: Waddle never makes anyone feel guilty.
struct WaddleView: View {
    enum Pose {
        case lookingUp, friendly, waving, counting, caring, shy, joyful

        fileprivate var image: ImageResource {
            switch self {
            case .lookingUp: .waddleLookingUp
            case .friendly: .waddleFriendly
            case .waving: .waddleWaving
            case .counting: .waddleCounting
            case .caring: .waddleCaring
            case .shy: .waddleShy
            case .joyful: .waddleJoyful
            }
        }
    }

    let pose: Pose

    var body: some View {
        Image(pose.image)
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
}

#Preview {
    WaddleView(pose: .lookingUp).frame(height: 200)
}
