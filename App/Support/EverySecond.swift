import AufblickCore
import SwiftUI

/// Draws its content again whenever a countdown shows another second, and nothing around it.
///
/// `TimelineView(.periodic)` and `Text(timerInterval:)` would be shorter. But as soon as one of them is inside another
/// `TimelineView`, SwiftUI draws the whole screen again for every frame: two thirds of a processor core in the simulator
/// while nobody touched anything.
struct EverySecond<Content: View>: View {
    let countdown: Countdown
    @ViewBuilder let content: (Date) -> Content

    private struct Run: Equatable {
        let countdown: Countdown
        let isVisible: Bool
    }

    @Environment(\.scenePhase) private var scenePhase
    /// Only makes the content draw again. What it shows always comes from the current time.
    @State private var redraws = 0

    private var isVisible: Bool { scenePhase != .background }

    var body: some View {
        let _ = redraws
        content(.now)
            // Also ends when the view leaves the screen, for example for the other tab.
            .task(id: Run(countdown: countdown, isVisible: isVisible)) {
                if isVisible { await run() }
            }
    }

    private func run() async {
        // The other tab stopped it, and nobody drew it since.
        redraws += 1
        while let next = countdown.nextChange(after: .now) {
            do { try await Task.sleep(towards: next) } catch { return }
            redraws += 1
        }
    }
}

extension Task where Success == Never, Failure == Never {
    /// Sleeps until `date`, but never longer than a second, because someone can change the clock meanwhile.
    static func sleep(towards date: Date) async throws {
        try await sleep(for: .seconds(min(1, max(0, date.timeIntervalSinceNow))))
    }
}

/// The time that is left, large enough to read in passing.
struct CountdownText: View {
    let countdown: Countdown

    var body: some View {
        EverySecond(countdown: countdown) { now in
            let left = Duration.seconds(countdown.seconds(at: now))
            Text(left, format: .time(pattern: .minuteSecond))
                .accessibilityHidden(true)
                .overlay {
                    // "5 minutes, 54 seconds" instead of "5:54". VoiceOver says it when someone moves there, not every
                    // second. Not as the label of the text, because Apple's audit takes a longer label for clipped text.
                    Color.clear
                        .accessibilityElement()
                        .accessibilityLabel(Text(left, format: .units(allowed: [.minutes, .seconds], width: .wide)))
                }
        }
        .font(.system(.largeTitle, design: .rounded, weight: .bold))
        .monospacedDigit()
    }
}

#if DEBUG
#Preview { CountdownText(countdown: Countdown(from: .now, to: .now.addingTimeInterval(65))) }
#endif
