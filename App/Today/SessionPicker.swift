import AufblickCore
import SwiftUI

/// Asks how long, and says what follows before the user commits: a break of the same length, or the end of the day.
/// Below that, someone can already choose what to do then. One tap on a length and one on the button stay enough.
struct SessionPicker: View {
    let choices: [Int]
    /// Goes on while someone tries other lengths, because that's what the moment is for.
    let wait: Wait
    /// Other things to do, for the button.
    let ideas: [IdeaID]
    /// What comes after a session of this length that starts now.
    let statusAfter: (_ minutes: Int) -> BlockingStatus?
    /// Also has to close the picker. `dismiss` would look like a decision against the session.
    let onStart: (_ minutes: Int, _ afterwards: Offer?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var minutes: Int
    /// What someone reached for, although a session opens all their apps. Stays while the picker is open, or the
    /// choices would jump away under a finger.
    @State private var reach: Reach?
    /// Stay for the same reason, even if another hour has other ideas.
    @State private var offers: [Offer]
    @State private var afterwards: Offer?
    /// Of one answer below the lengths. Grows with the text.
    @ScaledMetric private var rowHeight: Double = 49

    /// - Parameters:
    ///   - offers: For afterwards.
    ///   - underWay: What the user is doing already. It's chosen as long as nobody changes that.
    init(
        choices: [Int], preselected: Int, reach: Reach? = nil, offers: [Offer], underWay: Offer? = nil, wait: Wait,
        ideas: [IdeaID],
        statusAfter: @escaping (_ minutes: Int) -> BlockingStatus?,
        onStart: @escaping (_ minutes: Int, _ afterwards: Offer?) -> Void
    ) {
        self.choices = choices
        self.wait = wait
        self.ideas = ideas
        self.statusAfter = statusAfter
        _reach = State(initialValue: reach)
        _offers = State(initialValue: offers)
        _afterwards = State(initialValue: underWay)
        self.onStart = onStart
        _minutes = State(initialValue: choices.contains(preselected) ? preselected : choices.first ?? 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // With large text the lengths come first, or the chosen one would be out of sight.
                    if !dynamicTypeSize.isAccessibilitySize { reached }
                    LazyVGrid(columns: [column], spacing: 12) {
                        ForEach(choices, id: \.self) { choice in
                            ChoiceTile(title: minutesText(choice), isSelected: choice == minutes) { choose(choice) }
                        }
                    }
                    if dynamicTypeSize.isAccessibilitySize { reached }
                    if !offers.isEmpty { AfterwardsPicker(offers: offers, chosen: $afterwards) }
                }
                .padding()
            }
            .safeAreaInset(edge: .bottom) {
                // What it costs stays next to the button, however little fits the screen.
                VStack(spacing: 12) {
                    WhatFollows(minutes: minutes, statusAfter: statusAfter)
                        .pickerNote()
                        .accessibilityIdentifier("breakNote")
                    WaitingButton(.pickerStart(minutes: minutesText(minutes)), wait: wait, ideas: ideas) {
                        onStart(minutes, afterwards)
                    }
                        .accessibilityIdentifier("confirmSession")
                }
                .frame(maxWidth: .infinity)
                .padding()
                // Choices that scroll by shouldn't show around the button.
                .background(Color(.systemGroupedBackground))
            }
            .navigationTitle(Text(.pickerTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.pickerCancel) { dismiss() }
                }
            }
        }
        // From this size on, `lowest` would be higher than the screen, and iOS would jump between two sheets of nearly the
        // same height.
        .presentationDetents(dynamicTypeSize >= .xxxLarge ? [.large] : [lowest, .large])
        // The translucent default lets the orange button behind it shine through the choices.
        .presentationBackground(Color(.systemGroupedBackground))
        .onChange(of: choices) {
            // A new day or another clock can change what is left of the budget.
            if !choices.contains(minutes) { minutes = choices.last { $0 <= minutes } ?? choices.first ?? 0 }
        }
    }

    /// High enough for all answers, because nobody looks for a question that is out of sight. Where the screen is smaller,
    /// iOS stops at its top, and the answers scroll.
    private var lowest: PresentationDetent {
        guard !offers.isEmpty else { return .medium }
        // The title, two rows of lengths, the note, the button and all the space between them.
        let rest = 8.3 + (reach == nil ? 0 : 1.3)
        return .height(rowHeight * (rest + Double(offers.count) + 1))
    }

    private func choose(_ choice: Int) {
        guard choice != minutes else { return }
        minutes = choice
        // The note changes below the choices, where VoiceOver isn't looking.
        if case .limitReached = statusAfter(choice) { announce(.pickerEndsDay) }
    }

    @ViewBuilder
    private var reached: some View {
        if let reach {
            VStack(spacing: 4) {
                ReachedLabel(reach: reach).accessibilityIdentifier("reached")
                Text(.pickerOpensAll).pickerNote()
            }
        }
    }

    /// Next to each other, or below each other where "15 min" needs the whole width.
    private var column: GridItem {
        dynamicTypeSize.isAccessibilitySize ? GridItem(.flexible()) : GridItem(.adaptive(minimum: 96), spacing: 12)
    }
}

/// Names the time at which the apps open again. That moves on while the picker is open, so this looks once a second and
/// is drawn again when its text has changed.
private struct WhatFollows: View {
    let minutes: Int
    let statusAfter: (_ minutes: Int) -> BlockingStatus?

    /// Only makes the text draw again. What it says always comes from the current time.
    @State private var redraws = 0
    /// Stays while the picker closes. The session has started by then, so no other one can follow.
    @State private var last = ""

    private var text: String {
        switch statusAfter(minutes) {
        case .pause(let end):
            String(localized: .pickerBreakNote(
                minutes: minutesText(minutes), time: end.formatted(date: .omitted, time: .shortened)))
        case .limitReached: String(localized: .pickerEndsDay)
        default: last
        }
    }

    var body: some View {
        let _ = redraws
        let shown = text
        Text(verbatim: shown)
            .onChange(of: shown, initial: true) { last = shown }
            .task(id: shown) {
                while text == shown {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                }
                redraws += 1
            }
    }
}

private extension View {
    func pickerNote() -> some View {
        font(.subheadline)
            .foregroundStyle(Theme.secondaryText)
            .multilineTextAlignment(.center)
    }
}

#Preview {
    SessionPicker(
        choices: [2, 5, 10, 15, 30], preselected: 10, offers: [.idea(.tidyUp), .idea(.hum), .idea(.freshAir)],
        wait: Wait(for: .session), ideas: [.stretch, .lookFar]
    ) { minutes in
        minutes == 30
            ? .limitReached(resetsAt: .distantFuture) : .pause(until: .now.addingTimeInterval(Double(minutes) * 120))
    } onStart: { _, _ in }
}
