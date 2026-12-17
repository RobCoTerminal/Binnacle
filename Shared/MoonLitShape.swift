import SwiftUI

/// The lit part of the moon's disc, flat: a half disc on the bright side and,
/// across it, the terminator, half an ellipse whose half-width is r·|1 − 2k|
/// for a lit fraction k (taken out of the half disc for a crescent, added to
/// it for a gibbous moon). `limb` turns it: degrees clockwise from straight
/// up to the middle of the lit edge (`Almanac.brightLimb`).
struct MoonLitShape: Shape {
    var illumination: Double
    var limb: Double

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        let k = min(max(illumination, 0), 1)
        guard k > 0.001 else { return Path() }
        let b = r * (1 - 2 * k)
        let steps = 48
        var points: [CGPoint] = []
        // The bright limb, left to right over the top (y grows downward).
        for i in 0...steps {
            let t = Double.pi + Double.pi * Double(i) / Double(steps)
            points.append(CGPoint(x: r * cos(t), y: r * sin(t)))
        }
        // The terminator back from right to left, bulging up for a crescent, down for a gibbous moon.
        for i in 1..<steps {
            let t = Double.pi * Double(i) / Double(steps)
            points.append(CGPoint(x: r * cos(t), y: -b * sin(t)))
        }
        let turn = CGAffineTransform(rotationAngle: limb * .pi / 180)
            .concatenating(CGAffineTransform(translationX: rect.midX, y: rect.midY))
        var path = Path()
        path.addLines(points.map { $0.applying(turn) })
        path.closeSubpath()
        return path
    }
}
