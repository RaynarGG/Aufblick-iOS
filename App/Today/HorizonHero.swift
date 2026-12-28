import AufblickCore
import SwiftUI

/// Aufblick's signature: the sky behind Waddle shows the state of your day.
///
/// Daylight means you can start a session, sunset that one is running, and the break is night. The ring
/// around sun and moon shows how much of the time is left. The text always says the same thing.
struct HorizonHero: View {
    /// `nil` until the user has chosen which apps to protect.
    let status: BlockingStatus?
    let state: BlockingState
    /// What the user has just finished.
    var finished: Offer?
    /// Whether the user is doing something from this screen right now.
    var isBusy = false
    /// How much the navigation bar adds to the clock's area. It differs between versions of iOS.
    var barHeight: CGFloat = 0

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var sky: Sky { Sky(status) }

    /// Next to the settings button, like a title in the bar, so the first offer stays high on the screen. Large text
    /// needs the whole width instead, and before the setup there is room enough.
    private var standsInTheBar: Bool { status != nil && !dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                Text(title)
                    .font(.title2.weight(.semibold))
                detail
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(sky.ink)
            .padding(.horizontal, standsInTheBar ? 60 : 16)
            // Bars start with their buttons right below the clock. A little lower, the first line is level with them.
            .padding(.top, standsInTheBar ? 10 - barHeight : 0)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("status")

            landscape
                .containerRelativeFrame(.vertical) { height, _ in landscapeHeight(in: height) }
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(colors: [sky.top, sky.bottom], startPoint: .top, endPoint: .bottom)
        }
        .background(alignment: .top) {
            // Continues the sky behind the navigation bar and the clock, and above when the screen is pulled down.
            sky.top.frame(height: 600).offset(y: -600)
        }
    }

    /// Before the setup the sky fills the screen. Afterwards it leaves room for the ideas, and at
    /// accessibility sizes the text needs that room even more.
    private func landscapeHeight(in screen: CGFloat) -> CGFloat {
        if dynamicTypeSize.isAccessibilitySize { return 180 }
        return status == nil ? max(260, screen * 0.46) : max(200, screen * 0.28)
    }

    private var title: LocalizedStringResource {
        switch status {
        case nil: .setupTitle
        case .ready where finished != nil: .ideasFinishedTitle
        case .ready: isBusy ? .statusBusyTitle : .statusReadyTitle
        case .session: .statusSessionTitle
        case .emergency: .statusEmergencyTitle
        case .pause: .statusPauseTitle
        case .limitReached: .statusLimitTitle
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch status {
        case nil:
            Text(.setupDetail)
        case .ready:
            if let finished {
                Text(finished.title).lineLimit(3)
            } else {
                Text(isBusy ? .statusBusyDetail : .statusReadyDetail)
            }
        case .session(let end), .emergency(let end), .pause(let end):
            if let countdown { CountdownText(countdown: countdown) }
            Text(.statusUntil(time: end.formatted(date: .omitted, time: .shortened)))
        case .limitReached:
            Text(.statusLimitDetail)
        }
    }

    private var pose: WaddleView.Pose {
        if finished != nil { return .joyful }
        return switch status {
        case nil: .waving
        case .ready: isBusy ? .friendly : .lookingUp
        case .session: .counting
        case .emergency: .shy
        case .pause, .limitReached: .friendly
        }
    }

    private var landscape: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                if sky.isNight { Stars().fill(.white.opacity(0.7)) }
                light
                    .frame(width: size.height * 0.8, height: size.height * 0.8)
                    .position(x: size.width / 2, y: size.height * 0.48)
                Hill(crest: 0.62).fill(sky.farHill)
                Hill(crest: 0.78, mirrored: true).fill(sky.nearHill)
                WaddleView(pose: pose)
                    .frame(height: size.height * 0.76)
                    .position(x: size.width / 2, y: size.height * 0.53)
            }
            .clipped()
        }
    }

    /// Sun or moon, directly behind Waddle, so the dark feathers stand out from the night.
    private var light: some View {
        Circle()
            .fill(sky.light)
            .padding(12)
            .overlay {
                if let countdown {
                    Circle().inset(by: 3).stroke(sky.light.opacity(0.3), lineWidth: 5)
                    EverySecond(countdown: countdown) { now in
                        Circle().inset(by: 3)
                            .trim(from: 0, to: countdown.share(at: now))
                            .stroke(sky.light, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                }
            }
    }

    /// The session, pass or break that is running.
    private var countdown: Countdown? {
        switch status {
        case nil, .ready, .limitReached: nil
        case .session(let end): Countdown(from: state.sessionStart ?? .distantPast, to: end)
        case .emergency(let end):
            Countdown(from: end.addingTimeInterval(-Double(SessionRules.emergencyPassMinutes) * 60), to: end)
        case .pause(let end): Countdown(from: state.sessionEnd ?? .distantPast, to: end)
        }
    }
}

/// The top of the sky once more, in front of what is scrolled up, so nothing runs into the clock.
///
/// It lies still and has the color that is there anyway, so nobody sees it before something passes behind it, and
/// scrolling costs nothing extra. Fading the text itself had to be computed anew for every frame.
struct ClockCover: View {
    let status: BlockingStatus?
    /// How far down the clock's area reaches.
    let clockHeight: CGFloat

    var body: some View {
        let color = Sky(status).top
        // Solid behind the clock, then soft, and gone before the first line of text that isn't scrolled.
        LinearGradient(
            stops: [.init(color: color, location: 0.7), .init(color: color.opacity(0), location: 1)],
            startPoint: .top, endPoint: .bottom)
            .frame(height: clockHeight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Colors of one sky. `ink` has at least 4.5:1 on both gradient ends, in light and dark mode.
private struct Sky {
    let top, bottom, light, farHill, nearHill, ink: Color
    let isNight: Bool

    init(_ status: BlockingStatus?) {
        isNight = status?.isNight ?? false
        switch status {
        case nil, .ready:
            top = Color(light: 0xBFE0F2, dark: 0x1F4257)
            bottom = Color(light: 0xFBE7D4, dark: 0x7A5238)
            light = Color(light: 0xFFF3D9, dark: 0xF8D5B4)
            farHill = Color(light: 0xB9D3B0, dark: 0x34503F)
            nearHill = Color(light: 0x8FB98A, dark: 0x263D30)
            ink = Color(light: 0x1C2438, dark: 0xFFFFFF)
        case .session, .emergency:
            top = Color(light: 0xF8D5B4, dark: 0x5A3A2C)
            bottom = Color(light: 0xEE9A54, dark: 0xA4530F)
            light = Color(light: 0xFFF1D6, dark: 0xF8D5B4)
            farHill = Color(light: 0xB98A5E, dark: 0x4A3A2C)
            nearHill = Color(light: 0x8F6A48, dark: 0x33281F)
            ink = Color(light: 0x1C2438, dark: 0xFFFFFF)
        case .pause, .limitReached:
            top = Color(hex: 0x1C2438)
            bottom = Color(hex: 0x3A4763)
            light = Color(hex: 0xF4EBDD)
            farHill = Color(hex: 0x2C3852)
            nearHill = Color(hex: 0x202A40)
            ink = .white
        }
    }
}

extension BlockingStatus {
    /// Breaks and a spent budget are shown as night.
    var isNight: Bool {
        switch self {
        case .pause, .limitReached: true
        case .ready, .session, .emergency: false
        }
    }
}

private struct Hill: Shape {
    /// Height of the crest, as a share of the view's height from the top.
    let crest: CGFloat
    var mirrored = false

    func path(in rect: CGRect) -> Path {
        let crestY = rect.height * crest
        let valleyY = min(rect.height, crestY + rect.height * 0.16)
        let (left, right) = mirrored ? (valleyY, crestY) : (crestY, valleyY)
        return Path { path in
            path.move(to: CGPoint(x: 0, y: left))
            path.addCurve(
                to: CGPoint(x: rect.width, y: right),
                control1: CGPoint(x: rect.width * 0.35, y: crestY - rect.height * 0.08),
                control2: CGPoint(x: rect.width * 0.65, y: crestY + rect.height * 0.08)
            )
            path.addLine(to: CGPoint(x: rect.width, y: rect.height))
            path.addLine(to: CGPoint(x: 0, y: rect.height))
            path.closeSubpath()
        }
    }
}

private struct Stars: Shape {
    /// Fixed positions, so the sky doesn't flicker when the view redraws.
    private static let stars: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
        (0.08, 0.20, 2.5), (0.17, 0.46, 2), (0.27, 0.10, 3), (0.36, 0.34, 2), (0.47, 0.06, 2.5),
        (0.58, 0.26, 2), (0.69, 0.08, 3), (0.78, 0.38, 2), (0.88, 0.16, 2.5), (0.94, 0.48, 2),
    ]

    func path(in rect: CGRect) -> Path {
        Path { path in
            for star in Self.stars {
                path.addEllipse(in: CGRect(
                    x: rect.width * star.x, y: rect.height * star.y, width: star.size, height: star.size))
            }
        }
    }
}

#if DEBUG
/// Only for one build: does what SwiftUI does on its own thread during animations.
enum OffMain {
    static func run() {
        guard let what = UserDefaults.standard.string(forKey: "offMain") else { return }
        let color = what == "old" ? Color(oldLight: 0xF5CDA6, dark: 0xB98A5E) : Theme.brandUnfilled
        let shapes: [any Shape] = what == "shapes" ? [Hill(crest: 0.5), Stars()] : []
        Task.detached {
            try? await Task.sleep(for: .seconds(4))
            _ = color.resolve(in: EnvironmentValues())
            for shape in shapes { _ = shape.path(in: CGRect(x: 0, y: 0, width: 100, height: 100)) }
        }
    }
}
#endif
