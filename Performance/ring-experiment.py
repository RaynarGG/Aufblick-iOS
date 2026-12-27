#!/usr/bin/env python3
"""Lets launch arguments choose how the ring and the countdown are drawn. Only for measuring, never part of the app."""
import pathlib

file = pathlib.Path("App/Today/HorizonHero.swift")
text = file.read_text()


def replace(old, new):
    global text
    assert text.count(old) == 1, old
    text = text.replace(old, new)


replace(
    "TimelineView(.periodic(from: .now, by: 1)) { context in ring(at: context.date) }",
    "ringExperiment")
replace("""            Text(timerInterval: min(.now, end)...end, countsDown: true)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
""", """            countdownExperiment(until: end)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
""")
replace("""    @ViewBuilder
    private func ring(at now: Date) -> some View {
""", """    @ViewBuilder
    private var ringExperiment: some View {
        switch UserDefaults.standard.string(forKey: "ring") {
        case "none": EmptyView()
        case "still": ring(at: .now)
        case "every10": TimelineView(.periodic(from: .now, by: 10)) { context in ring(at: context.date) }
        case "fixedStart":
            TimelineView(.periodic(from: state.sessionStart ?? .now, by: 1)) { context in ring(at: context.date) }
        case "task": EverySecond { ring(at: $0) }
        default: TimelineView(.periodic(from: .now, by: 1)) { context in ring(at: context.date) }
        }
    }

    @ViewBuilder
    private func countdownExperiment(until end: Date) -> some View {
        switch UserDefaults.standard.string(forKey: "countdown") {
        case "none": Text(verbatim: "5:00")
        case "task":
            EverySecond { now in
                Text(Duration.seconds(max(0, end.timeIntervalSince(now)).rounded()), format: .time(pattern: .minuteSecond))
            }
        default: Text(timerInterval: min(.now, end)...end, countsDown: true)
        }
    }

    @ViewBuilder
    private func ring(at now: Date) -> some View {
""")
text += """
private struct EverySecond<Content: View>: View {
    @ViewBuilder let content: (Date) -> Content
    @State private var now = Date.now

    var body: some View {
        content(now).task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                now = .now
            }
        }
    }
}
"""
file.write_text(text)

# The clock around both tabs, which changes the status on time.
file = pathlib.Path("App/RootView.swift")
text = file.read_text()
replace("TimelineView(.explicit(blocking.statusChanges(after: .now))) { context in", "rootExperiment { context in")
replace("""    private func scenePhaseChanged(""", """    @ViewBuilder
    private func rootExperiment(@ViewBuilder content: @escaping (Moment) -> some View) -> some View {
        let changes = blocking.statusChanges(after: .now)
        switch UserDefaults.standard.string(forKey: "root") {
        case "none": content(Moment(date: .now))
        case "noFuture": TimelineView(.explicit(Array(changes.dropLast()))) { content(Moment(date: $0.date)) }
        default: TimelineView(.explicit(changes)) { content(Moment(date: $0.date)) }
        }
    }

    private struct Moment { let date: Date }

    private func scenePhaseChanged(""")
file.write_text(text)
