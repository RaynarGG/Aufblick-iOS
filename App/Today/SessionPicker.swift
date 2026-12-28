import AufblickCore
import SwiftUI

/// Asks how long, and says what follows before the user commits: a break of the same length, or the end of the day.
struct SessionPicker: View {
    let choices: [Int]
    /// Goes on while someone tries other lengths, because that's what the moment is for.
    let wait: Wait
    /// What comes after a session of this length that starts now.
    let statusAfter: (_ minutes: Int) -> BlockingStatus?
    /// Also has to close the picker. `dismiss` would look like a decision against the session.
    let onStart: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var minutes: Int
    /// What someone reached for, although a session opens all their apps. Stays while the picker is open, or the
    /// choices would jump away under a finger.
    @State private var reach: Reach?

    init(
        choices: [Int], preselected: Int, reach: Reach? = nil, wait: Wait,
        statusAfter: @escaping (_ minutes: Int) -> BlockingStatus?, onStart: @escaping (Int) -> Void
    ) {
        self.choices = choices
        self.wait = wait
        self.statusAfter = statusAfter
        _reach = State(initialValue: reach)
        self.onStart = onStart
        _minutes = State(initialValue: choices.contains(preselected) ? preselected : choices.first ?? 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // With large text the lengths come first, or the chosen one would be out of sight.
                    if !dynamicTypeSize.isAccessibilitySize { reached }
                    if UserDefaults.standard.bool(forKey: "plainGrid") {
                        Tiles(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 3) { tiles }
                    } else {
                        LazyVGrid(columns: [column], spacing: 12) { tiles }
                    }
                    if dynamicTypeSize.isAccessibilitySize { reached }
                }
                .padding()
            }
            .safeAreaInset(edge: .bottom) {
                // What it costs stays next to the button, however little fits the screen.
                VStack(spacing: 12) {
                    WhatFollows(minutes: minutes, statusAfter: statusAfter)
                        .pickerNote()
                        .accessibilityIdentifier("breakNote")
                    WaitingButton(.pickerStart(minutes: minutesText(minutes)), wait: wait) { onStart(minutes) }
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
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        // The translucent default lets the orange button behind it shine through the choices.
        .presentationBackground(Color(.systemGroupedBackground))
        .onChange(of: choices) {
            // A new day or another clock can change what is left of the budget.
            if !choices.contains(minutes) { minutes = choices.last { $0 <= minutes } ?? choices.first ?? 0 }
        }
    }

    private var tiles: some View {
        ForEach(choices, id: \.self) { choice in
            ChoiceTile(title: minutesText(choice), isSelected: choice == minutes) { choose(choice) }
        }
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

/// Columns of the same width. Unlike a lazy grid, it keeps every tile, also while the number of columns changes.
private nonisolated struct Tiles: Layout {
    let columns: Int
    private let spacing: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let heights = rowHeights(subviews, width: width)
        return CGSize(width: width, height: heights.reduce(0, +) + spacing * CGFloat(max(0, heights.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let tile = tileWidth(in: bounds.width)
        var y = bounds.minY
        for (row, height) in rowHeights(subviews, width: bounds.width).enumerated() {
            for (column, subview) in subviews.dropFirst(row * columns).prefix(columns).enumerated() {
                subview.place(
                    at: CGPoint(x: bounds.minX + CGFloat(column) * (tile + spacing), y: y),
                    proposal: ProposedViewSize(width: tile, height: height))
            }
            y += height + spacing
        }
    }

    private func tileWidth(in width: CGFloat) -> CGFloat {
        max(0, (width - spacing * CGFloat(columns - 1)) / CGFloat(columns))
    }

    private func rowHeights(_ subviews: Subviews, width: CGFloat) -> [CGFloat] {
        let tile = ProposedViewSize(width: tileWidth(in: width), height: nil)
        return stride(from: 0, to: subviews.count, by: columns).map { first in
            subviews.dropFirst(first).prefix(columns).map { $0.sizeThatFits(tile).height }.max() ?? 0
        }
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
    SessionPicker(choices: [2, 5, 10, 15, 30], preselected: 10, wait: Wait(for: .session)) { minutes in
        minutes == 30
            ? .limitReached(resetsAt: .distantFuture) : .pause(until: .now.addingTimeInterval(Double(minutes) * 120))
    } onStart: { _ in }
}
