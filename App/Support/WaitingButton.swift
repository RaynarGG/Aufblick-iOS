import AufblickCore
import SwiftUI

/// The main button on the way into the apps. It fills while there's a moment to think, and only works once it's full.
///
/// It moves once a second, together with the number, and rests in between. Only this button is drawn again for that.
/// The number says it all, so nobody needs to see the color or the motion.
struct WaitingButton: View {
    let title: LocalizedStringResource
    let wait: Wait
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Only makes the button draw again. What it shows always comes from the clock that the wait runs on.
    @State private var redraws = 0

    init(_ title: LocalizedStringResource, wait: Wait, action: @escaping () -> Void) {
        self.title = title
        self.wait = wait
        self.action = action
    }

    private var isStill: Bool { reduceMotion || UserDefaults.standard.bool(forKey: "stillButton") }

    var body: some View {
        let _ = redraws
        let now = Wait.Instant.now
        let seconds = wait.seconds(at: now)
        Button(action: action) {
            ZStack {
                Text(title).primaryLabel()
                // Keeps enough room for both. With large text one may need more lines, and nothing should move at the end.
                Text(.waitButton(seconds: wait.total)).primaryLabel().monospacedDigit().hidden()
            }
        }
        .primaryButton()
        .disabled(seconds > 0)
        .overlay {
            ZStack {
                if seconds > 0 { unfilled(seconds: seconds, share: wait.share(at: now)) }
            }
            .animation(isStill ? nil : .smooth(duration: 0.3), value: seconds > 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: seconds > 0 ? spoken(seconds) : ""))
        .task(id: wait) { await run() }
    }

    /// Lies on top of the real button, which iOS would draw gray while it doesn't work yet.
    private func unfilled(seconds: Int, share: Double) -> some View {
        Theme.brandUnfilled
            .overlay {
                Theme.brand
                    .scaleEffect(x: share, anchor: .leading)
                    .animation(isStill ? nil : .smooth(duration: 0.6), value: share)
            }
            .overlay { Text(.waitButton(seconds: seconds)).primaryLabel().monospacedDigit().padding(.horizontal, 12) }
            .clipShape(.capsule)
    }

    private func spoken(_ seconds: Int) -> String {
        let time = Duration.seconds(seconds).formatted(.units(allowed: [.seconds], width: .wide))
        return String(localized: .waitSpoken(time: time))
    }

    private func run() async {
        // The wait may have ended while nobody drew the button.
        redraws += 1
        while let next = wait.nextChange(after: .now) {
            do { try await Task.sleep(until: next, clock: .continuous) } catch { return }
            redraws += 1
            if wait.isOver(at: .now) { announce(.waitOver) }
        }
    }
}

#Preview {
    WaitingButton(.focusStartSession, wait: Wait(for: .session)) {}.padding()
}
