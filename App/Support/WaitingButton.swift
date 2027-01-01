import AufblickCore
import SwiftUI

/// The main button on the way into the apps. It's gray during the moment to think, and turns orange once it works.
///
/// Nothing in it moves or counts, because people only stare at that instead of thinking. VoiceOver hears in words that it isn't
/// ready yet, and again when it is.
struct WaitingButton: View {
    let title: LocalizedStringResource
    let wait: Wait
    let action: () -> Void

    /// Only makes the button draw again. What it shows always comes from the clock that the wait runs on.
    @State private var redraws = 0

    init(_ title: LocalizedStringResource, wait: Wait, action: @escaping () -> Void) {
        self.title = title
        self.wait = wait
        self.action = action
    }

    var body: some View {
        let _ = redraws
        let isOver = wait.isOver(at: .now)
        PrimaryButton(title, action: action)
            .disabled(!isOver)
            .overlay {
                // Lies on top of the real button, whose text iOS would draw too pale.
                if !isOver {
                    Theme.waiting
                        .overlay { Text(title).primaryLabel(Theme.onWaiting).padding(.horizontal, 20) }
                        .clipShape(.capsule)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .transition(.identity)
                }
            }
            .accessibilityValue(Text(verbatim: isOver ? "" : String(localized: .waitSpoken)))
            .task(id: wait) { await run() }
    }

    private func run() async {
        if !wait.isOver(at: .now) {
            do { try await Task.sleep(until: wait.end, clock: .continuous) } catch { return }
            announce(.waitOver)
        }
        // The wait may also have ended while nobody drew the button.
        redraws += 1
    }
}

#Preview { WaitingButton(.pickerStart(minutes: minutesText(10)), wait: Wait(for: .session)) {}.padding() }
