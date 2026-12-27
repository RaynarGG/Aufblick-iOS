import AufblickCore
import SwiftUI

/// Draws its content again whenever a countdown shows another second, and nothing around it.
///
/// `TimelineView(.periodic)` and `Text(timerInterval:)` would be shorter, but with them SwiftUI drew the whole screen again
/// for every frame: two thirds of a processor core in the simulator while nobody touched anything.
struct EverySecond<Content: View>: View {
    let countdown: Countdown
    @ViewBuilder let content: (Date) -> Content

    private struct Run: Equatable {
        let countdown: Countdown
        let isVisible: Bool
    }

    @Environment(\.scenePhase) private var scenePhase
    /// Makes the content draw again. It gets the current time, so it's right at once when the app comes back.
    @State private var lastChange = Date.distantPast

    private var isVisible: Bool { scenePhase != .background }

    var body: some View {
        content(max(lastChange, .now))
            // Also ends when the view leaves the screen, for example for the other tab.
            .task(id: Run(countdown: countdown, isVisible: isVisible)) {
                if isVisible { await run() }
            }
    }

    private func run() async {
        lastChange = .now
        while let next = countdown.nextChange(after: .now) {
            // Never longer than a second, because the clock can be set back meanwhile.
            let wait = min(1, max(0, next.timeIntervalSinceNow))
            do { try await Task.sleep(for: .seconds(wait)) } catch { return }
            lastChange = .now
        }
    }
}

/// The time that is left, large enough to read in passing.
struct CountdownText: View {
    let countdown: Countdown

    var body: some View {
        EverySecond(countdown: countdown) { now in
            let left = Duration.seconds(countdown.seconds(at: now))
            Text(left, format: .time(pattern: .minuteSecond))
                // "5 minutes, 54 seconds" instead of "5:54". VoiceOver says it when someone moves there, not every second.
                .accessibilityLabel(Text(left, format: .units(allowed: [.minutes, .seconds], width: .wide)))
        }
        .font(.system(.largeTitle, design: .rounded, weight: .bold))
        .monospacedDigit()
    }
}

#if DEBUG
#Preview { CountdownText(countdown: Countdown(from: .now, to: .now.addingTimeInterval(65))) }
#endif
