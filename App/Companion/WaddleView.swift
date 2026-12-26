import SwiftUI

/// Waddle, drawn in the same 200×210 design space as the Android app (`CompanionSlot.drawWaddle`).
/// Two things are special here: Waddle looks up at the sky, and is never sad.
struct WaddleView: View {
    enum Mood { case calm, cheering, sleepy }

    var mood: Mood = .calm

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 200, size.height / 210)
            context.translateBy(x: (size.width - 200 * scale) / 2, y: (size.height - 210 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            draw(in: context)
        }
        .accessibilityHidden(true)
    }

    private func draw(in context: GraphicsContext) {
        context.fill(oval(100, 192, 46, 9), with: .color(.black.opacity(0.12)))
        context.fill(Self.leftFoot, with: .color(Palette.beakShade))
        context.fill(mirrored(Self.leftFoot), with: .color(Palette.beakShade))
        context.fill(Self.body, with: .radialGradient(
            Gradient(colors: [Palette.bodyTop, Palette.bodyMiddle, Palette.bodyBottom]),
            center: CGPoint(x: 92, y: 82), startRadius: 0, endRadius: 77))

        let flipper = Self.leftFlipper.applying(
            rotation(degrees: mood == .cheering ? 24 : 0, around: CGPoint(x: 52, y: 118)))
        context.fill(flipper, with: .color(Palette.flipper))
        context.fill(mirrored(flipper), with: .color(Palette.flipper))

        context.fill(Self.belly, with: .linearGradient(
            Gradient(colors: [.white, Palette.bellyShade]),
            startPoint: CGPoint(x: 100, y: 78), endPoint: CGPoint(x: 100, y: 176)))

        for side in [-1.0, 1.0] {
            context.fill(oval(100 + 14 * side, 106, 13, 15), with: .color(.white))
            context.fill(oval(100 + 26 * side, 120, 9, 6.5), with: .color(Palette.cheek.opacity(0.6)))
            drawEye(at: 100 + 12 * side, in: context)
        }

        context.fill(Self.beak, with: .color(Palette.beak))
        context.stroke(Self.beakSeam, with: .color(Palette.beakShade), lineWidth: 1.6)
        context.fill(Self.scarf, with: .color(Palette.scarf))
        context.fill(Self.scarfTail, with: .color(Palette.scarfShade))
    }

    private func drawEye(at x: CGFloat, in context: GraphicsContext) {
        if mood == .sleepy {
            let lid = Path { path in
                path.addArc(
                    center: CGPoint(x: x, y: 106), radius: 7,
                    startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
            }
            context.stroke(lid, with: .color(Palette.eye), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        } else {
            // Android centers the pupils at 108. Four units higher makes Waddle look up.
            context.fill(oval(x, 104, 8.5, 8.5), with: .color(Palette.eye))
            context.fill(oval(x + 2.5, 100.5, 3, 3), with: .color(.white))
        }
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ radiusX: CGFloat, _ radiusY: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radiusX, y: y - radiusY, width: 2 * radiusX, height: 2 * radiusY))
    }

    private func mirrored(_ path: Path) -> Path {
        path.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 200, ty: 0))
    }

    private func rotation(degrees: CGFloat, around point: CGPoint) -> CGAffineTransform {
        CGAffineTransform(translationX: point.x, y: point.y)
            .rotated(by: degrees * .pi / 180)
            .translatedBy(x: -point.x, y: -point.y)
    }
}

private extension WaddleView {
    enum Palette {
        static let bodyTop = Color(light: 0x5A6A86, dark: 0x738098)
        static let bodyMiddle = Color(light: 0x3A4763, dark: 0x58637A)
        static let bodyBottom = Color(light: 0x26314A, dark: 0x475065)
        static let flipper = Color(light: 0x2C3852, dark: 0x4C566C)
        static let bellyShade = Color(hex: 0xE9EEF7)
        static let beak = Color(hex: 0xFFC766)
        static let beakShade = Color(hex: 0xF2A23E)
        static let cheek = Color(hex: 0xFF9DB0)
        static let eye = Color(hex: 0x1C2438)
        static let scarf = Color(hex: 0xEE9A54)
        static let scarfShade = Color(hex: 0xC96F27)
    }

    static let leftFoot = Path { path in
        path.move(to: CGPoint(x: 78, y: 182))
        path.addCurve(to: CGPoint(x: 60, y: 182), control1: CGPoint(x: 72, y: 186), control2: CGPoint(x: 62, y: 188))
        path.addCurve(to: CGPoint(x: 76, y: 172), control1: CGPoint(x: 60, y: 176), control2: CGPoint(x: 68, y: 172))
        path.closeSubpath()
    }

    static let body = Path { path in
        path.move(to: CGPoint(x: 52, y: 116))
        path.addCurve(to: CGPoint(x: 100, y: 44), control1: CGPoint(x: 52, y: 76), control2: CGPoint(x: 72, y: 44))
        path.addCurve(to: CGPoint(x: 148, y: 116), control1: CGPoint(x: 128, y: 44), control2: CGPoint(x: 148, y: 76))
        path.addCurve(to: CGPoint(x: 100, y: 178), control1: CGPoint(x: 148, y: 154), control2: CGPoint(x: 128, y: 178))
        path.addCurve(to: CGPoint(x: 52, y: 116), control1: CGPoint(x: 72, y: 178), control2: CGPoint(x: 52, y: 154))
        path.closeSubpath()
    }

    static let leftFlipper = Path { path in
        path.move(to: CGPoint(x: 52, y: 118))
        path.addCurve(to: CGPoint(x: 38, y: 152), control1: CGPoint(x: 40, y: 124), control2: CGPoint(x: 34, y: 138))
        path.addCurve(to: CGPoint(x: 54, y: 122), control1: CGPoint(x: 46, y: 150), control2: CGPoint(x: 52, y: 138))
        path.closeSubpath()
    }

    static let belly = Path { path in
        path.move(to: CGPoint(x: 68, y: 130))
        path.addCurve(to: CGPoint(x: 100, y: 78), control1: CGPoint(x: 68, y: 100), control2: CGPoint(x: 82, y: 78))
        path.addCurve(to: CGPoint(x: 132, y: 130), control1: CGPoint(x: 118, y: 78), control2: CGPoint(x: 132, y: 100))
        path.addCurve(to: CGPoint(x: 100, y: 176), control1: CGPoint(x: 132, y: 160), control2: CGPoint(x: 118, y: 176))
        path.addCurve(to: CGPoint(x: 68, y: 130), control1: CGPoint(x: 82, y: 176), control2: CGPoint(x: 68, y: 160))
        path.closeSubpath()
    }

    static let beak = Path { path in
        path.addLines([
            CGPoint(x: 100, y: 116), CGPoint(x: 91, y: 123), CGPoint(x: 100, y: 128), CGPoint(x: 109, y: 123),
        ])
        path.closeSubpath()
    }

    static let beakSeam = Path { path in
        path.addLines([CGPoint(x: 91, y: 123), CGPoint(x: 100, y: 128), CGPoint(x: 109, y: 123)])
    }

    static let scarf = Path { path in
        path.move(to: CGPoint(x: 70, y: 150))
        path.addCurve(to: CGPoint(x: 130, y: 150), control1: CGPoint(x: 88, y: 160), control2: CGPoint(x: 112, y: 160))
        path.addLine(to: CGPoint(x: 127, y: 162))
        path.addCurve(to: CGPoint(x: 73, y: 162), control1: CGPoint(x: 111, y: 170), control2: CGPoint(x: 89, y: 170))
        path.closeSubpath()
    }

    static let scarfTail = Path { path in
        path.addLines([CGPoint(x: 118, y: 158), CGPoint(x: 128, y: 178), CGPoint(x: 114, y: 172)])
        path.closeSubpath()
    }
}

#Preview {
    HStack {
        WaddleView(mood: .calm)
        WaddleView(mood: .cheering)
        WaddleView(mood: .sleepy)
    }
    .padding()
}
