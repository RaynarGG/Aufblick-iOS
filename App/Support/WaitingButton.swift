import AufblickCore
import SwiftUI

/// The main button on the way into the apps. It fills while there's a moment to think, and only works once it's full.
///
/// Meanwhile it offers other things to do. No seconds, because whoever sees them counts along instead of thinking. What the
/// button does stays above the ideas, so nobody takes one of them for it. It moves a bit once a second and rests in between.
/// Only this button is drawn again for that. The words say that it's not ready yet, so nobody needs to see the color or the
/// motion.
struct WaitingButton: View {
    let title: LocalizedStringResource
    let wait: Wait
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Stay the same for the whole wait. Whoever shows the button may ask for them again, and gets another order.
    @State private var ideas: [IdeaID]
    /// Only makes the button draw again. What it shows always comes from the clock that the wait runs on.
    @State private var redraws = 0

    init(_ title: LocalizedStringResource, wait: Wait, ideas: [IdeaID], action: @escaping () -> Void) {
        self.title = title
        self.wait = wait
        _ideas = State(initialValue: ideas)
        self.action = action
    }

    private var isStill: Bool { reduceMotion || DebugMotion.isReduced }

    var body: some View {
        let _ = redraws
        let now = Wait.Instant.now, isOver = wait.isOver(at: now)
        let idea = wait.turn(at: now, of: ideas.count).map { ideas[$0] }
        Button(action: action) {
            ZStack {
                Text(title).primaryLabel()
                // Keeps enough room for both, so nothing moves at the end. Every idea has one line.
                waiting(ideas.first).hidden()
            }
        }
        .primaryButton()
        .disabled(!isOver)
        .overlay {
            ZStack {
                if !isOver { unfilled(share: wait.share(at: now), idea: idea) }
            }
            .animation(isStill ? nil : .smooth(duration: 0.3), value: isOver)
            .allowsHitTesting(false)
            // VoiceOver only says what the button waits for. It would never get through with the ideas.
            .accessibilityHidden(true)
        }
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: isOver ? "" : String(localized: .waitSpoken)))
        .task(id: wait) { await run() }
    }

    /// Lies on top of the real button, which iOS would draw gray while it doesn't work yet.
    private func unfilled(share: Double, idea: IdeaID?) -> some View {
        Theme.brandUnfilled
            .overlay {
                // With Reduce Motion, it's full all at once at the end.
                if !isStill {
                    Theme.brand
                        .scaleEffect(x: share, anchor: .leading)
                        .animation(.smooth(duration: 0.6), value: share)
                }
            }
            .overlay { waiting(idea).padding(.horizontal, 20) }
            .clipShape(.capsule)
    }

    @ViewBuilder
    private func waiting(_ idea: IdeaID?) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            // An idea would need three or four lines here, too many to read in time, and would hide the lengths.
            Text(.waitBreath).primaryLabel()
        } else {
            VStack(spacing: 2) {
                Text(.waitTitle(action: String(localized: title))).primaryLabel()
                if let idea {
                    ZStack {
                        Text(idea.instead)
                            .font(.subheadline)
                            .foregroundStyle(Theme.onBrand)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .id(idea)
                            // One after the other, because two on top of each other can't be read. Nothing moves, so it's
                            // the same with Reduce Motion.
                            .transition(.asymmetric(
                                insertion: .opacity.animation(.easeIn(duration: 0.2).delay(0.15)),
                                removal: .opacity.animation(.easeOut(duration: 0.15))))
                    }
                    .animation(.easeInOut(duration: 0.35), value: idea)
                }
            }
        }
    }

    private func run() async {
        // The wait may have ended while nobody drew the button.
        redraws += 1
        while let next = wait.nextChange(after: .now, ideas: ideas.count) {
            do { try await Task.sleep(until: next, clock: .continuous) } catch { return }
            redraws += 1
            if wait.isOver(at: .now) { announce(.waitOver) }
        }
    }
}

#Preview {
    WaitingButton(
        .pickerStart(minutes: minutesText(10)), wait: Wait(for: .session), ideas: [.stretch, .childhoodStory]
    ) {}
        .padding()
}
