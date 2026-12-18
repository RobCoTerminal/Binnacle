import XCTest
import UIKit

/// The contrast of what an element's screenshot shows, measured the way run 50274972688's
/// reading measured its Element Screenshots: each pixel's relative luminance (WCAG 2.2), the
/// ground the median, the ink the brightest 0.5% or the darkest, whichever lies further from
/// the ground, and the ratio between them. Apple doesn't say how the audit samples; in that
/// run it failed 28 texts that measure 8.6 to 14.1:1 this way, and 13 that measure 4.7 to
/// 6.1:1, so `KnownIssues` lets a contrast issue through when the pixels themselves measure
/// 4.5:1 or more (Claude's default bar). An element drawn at opacity 0 on plain cloth measures
/// about 1:1 and still fails.
enum Contrast {
    struct Reading: Sendable {
        let ratio: Double
        /// "light" or "dark" ink.
        let ink: String

        var text: String { String(format: "%.1f:1, %@ ink", ratio, ink) }
    }

    /// nil when the screenshot can't be read. The whole frame is read, at the screen's scale.
    @MainActor static func reading(of screenshot: XCUIScreenshot) -> Reading? {
        guard let image = screenshot.image.cgImage else { return nil }
        let width = image.width, height = image.height
        guard width > 0, height > 0, width * height <= 4_000_000 else { return nil }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        var levels: [Double] = []
        levels.reserveCapacity(width * height)
        for i in stride(from: 0, to: bytes.count, by: 4) {
            levels.append(luminance(bytes[i], bytes[i + 1], bytes[i + 2]))
        }
        levels.sort()
        let last = Double(levels.count - 1)
        let ground = levels[levels.count / 2]
        let dark = levels[Int((last * 0.005).rounded())]
        let light = levels[Int((last * 0.995).rounded())]
        let lightInk = light - ground >= ground - dark
        let ink = lightInk ? light : dark
        let ratio = (max(ink, ground) + 0.05) / (min(ink, ground) + 0.05)
        return Reading(ratio: ratio, ink: lightInk ? "light" : "dark")
    }

    /// WCAG 2.2's relative luminance of an sRGB colour.
    static func luminance(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Double {
        func linear(_ c: UInt8) -> Double {
            let v = Double(c) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }
}
