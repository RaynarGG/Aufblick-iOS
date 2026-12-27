import Foundation
import Testing
@testable import AufblickCore

@Suite struct CountdownTests {
    /// With a fraction, because real sessions don't start on a full second.
    private let start = Date(timeIntervalSinceReferenceDate: 820_000_000.337)
    private var countdown: Countdown { Countdown(from: start, to: start + 600) }

    /// 0:00 would say that it's over while the apps are still open.
    @Test(arguments: [(0.0, 600), (0.3, 600), (1, 599), (1.4, 599), (599, 1), (599.9, 1), (600, 0), (700, 0)])
    func countsLikePeopleDo(elapsed: Double, seconds: Int) {
        #expect(countdown.seconds(at: start + elapsed) == seconds)
    }

    /// A timer never fires exactly on time. Whoever looks at each change still sees every second once, in order.
    @Test(arguments: [-0.02, 0, 0.02, 0.3]) func showsEverySecondOnce(delay: Double) throws {
        var now = start, shown = [countdown.seconds(at: start)]
        while let next = countdown.nextChange(after: now) {
            #expect(next > now && next.timeIntervalSince(now) < 1.05)
            now = next + delay
            shown.append(countdown.seconds(at: now))
            try #require(shown.count <= 601)
        }
        #expect(shown == Array((0...600).reversed()))
    }

    /// The screen can appear at any time, not only on a full second.
    @Test func theNextChangeIsNeverLate() {
        for _ in 0..<500 {
            let now = start + .random(in: 0..<599.9)
            guard let next = countdown.nextChange(after: now) else { Issue.record("Stopped at \(now)"); return }
            #expect(countdown.seconds(at: next) == countdown.seconds(at: now) - 1)
            #expect(next.timeIntervalSince(now) <= 1.05)
        }
    }

    @Test func endsWithTheStatus() {
        #expect(countdown.nextChange(after: start + 599.5) == countdown.end)
        #expect(countdown.nextChange(after: countdown.end) == nil)
        #expect(countdown.nextChange(after: countdown.end + 60) == nil)
    }

    /// After a pause of the app, seconds are missing, but none is wrong.
    @Test func isRightAfterAnyGap() {
        #expect(countdown.seconds(at: start + 420.2) == 180)
        #expect(countdown.nextChange(after: start + 420.2) == start + 421)
    }

    @Test func aClockThatIsSetBackNeverAddsTime() {
        #expect(countdown.seconds(at: start - 40) == 600)
        #expect(countdown.share(at: start - 40) == 1)
    }

    @Test func theRingAgreesWithTheTime() {
        #expect(countdown.share(at: start) == 1)
        #expect(countdown.share(at: start + 300) == 0.5)
        #expect(countdown.share(at: start + 599.5) == 1.0 / 600)
        #expect(countdown.share(at: countdown.end) == 0)
        #expect(Countdown(from: start, to: start).share(at: start) == 0)
    }
}
