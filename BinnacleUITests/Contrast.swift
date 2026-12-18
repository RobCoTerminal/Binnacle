import XCTest
import UIKit

/// The contrast of what an element's screenshot shows, measured the way run 50274972688's
/// reading measured its Element Screenshots: each pixel's relative luminance (WCAG 2.2), the
/// ground the median, the ink the brightest 0.5% or the darkest, whichever gives the greater
/// ratio against the ground, and that ratio. (Taking whichever lay further from the ground in
/// luminance put a brass button's rim highlight before its dark words: Share… measured 1.9:1
/// where its words measure 5.6:1.) Only the part of the frame on the screen is read. Apple
/// doesn't say how the audit samples; in that run it failed 28 texts that measure 8.6 to
/// 14.1:1 this way, and 13 that measure 4.7 to 6.1:1, so `KnownIssues` lets a contrast issue
/// through when the pixels themselves measure 4.5:1 or more (Claude's default bar). An element
/// drawn at opacity 0 on plain cloth measures about 1:1 and still fails, unless the screen's
/// edge cuts it and less than half of it is on the screen across or down, where the edge cuts
/// it (`KnownIssues`, plain ground).
enum Contrast {
    struct Reading: Sendable {
        let ratio: Double
        /// "light" or "dark" ink.
        let ink: String

        var text: String { String(format: "%.1f:1, %@ ink", ratio, ink) }
    }

    /// nil when the screenshot can't be read. `frame` is the element's frame and `visible` the
    /// part of it on the screen, both in points. XCTest's screenshot of an element is its whole
    /// frame, black (0, 0, 0) past the screen's edge, and up to 2 px short of the frame at the
    /// screen's scale, at its right or its foot (run 50274972688's 147 Element Screenshots;
    /// its onboarding note and logbook tiles ran past the screen's foot, the only cuts it saw).
    /// So where the screen's edge cuts the frame, the shot is cropped to the visible part at the
    /// screen's whole-number scale, inward to whole pixels, which leaves out a row blended with
    /// the black where a frame lies off the pixel grid; and on the sides the edge cuts, any rows
    /// or columns left that are pure black are dropped, in case the shot wasn't the whole frame
    /// or its black began a pixel early.
    @MainActor static func reading(of screenshot: XCUIScreenshot, frame: CGRect, visible: CGRect) -> Reading? {
        guard let whole = screenshot.image.cgImage, frame.width > 0, frame.height > 0 else { return nil }
        // Which sides the screen's edge cuts (an intersection can differ from the frame by a hair).
        let cut = (left: visible.minX > frame.minX + 0.01, right: visible.maxX < frame.maxX - 0.01,
                   top: visible.minY > frame.minY + 0.01, bottom: visible.maxY < frame.maxY - 0.01)
        var image = whole
        if cut.left || cut.right || cut.top || cut.bottom {
            // The screen's scale, a whole number (3, or 2 on the SE), from the frame's longer side.
            let w = CGFloat(whole.width), h = CGFloat(whole.height)
            let scale = (frame.width >= frame.height ? w / frame.width : h / frame.height).rounded()
            if scale >= 1, abs(w - frame.width * scale) <= 2.5, abs(h - frame.height * scale) <= 2.5 {
                // Inward, past a hundredth of a pixel of float noise (a frame 14.333333333333371 pt tall).
                let x0 = ((visible.minX - frame.minX) * scale - 0.01).rounded(.up)
                let x1 = min(((visible.maxX - frame.minX) * scale + 0.01).rounded(.down), w)
                let y0 = ((visible.minY - frame.minY) * scale - 0.01).rounded(.up)
                let y1 = min(((visible.maxY - frame.minY) * scale + 0.01).rounded(.down), h)
                guard x1 > x0, y1 > y0,
                      let part = whole.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
                else { return nil }
                image = part
            }
        }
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
        // The bitmap's first row is the image's top row.
        func black(_ x: Int, _ y: Int) -> Bool {
            let i = (y * width + x) * 4
            return bytes[i] == 0 && bytes[i + 1] == 0 && bytes[i + 2] == 0
        }
        var left = 0, right = width, top = 0, bottom = height
        if cut.top { while top < bottom, (left..<right).allSatisfy({ black($0, top) }) { top += 1 } }
        if cut.bottom { while bottom > top, (left..<right).allSatisfy({ black($0, bottom - 1) }) { bottom -= 1 } }
        if cut.left { while left < right, (top..<bottom).allSatisfy({ black(left, $0) }) { left += 1 } }
        if cut.right { while right > left, (top..<bottom).allSatisfy({ black(right - 1, $0) }) { right -= 1 } }
        guard right > left, bottom > top else { return nil }
        var levels: [Double] = []
        levels.reserveCapacity((right - left) * (bottom - top))
        for y in top..<bottom {
            for x in left..<right {
                let i = (y * width + x) * 4
                levels.append(luminance(bytes[i], bytes[i + 1], bytes[i + 2]))
            }
        }
        levels.sort()
        let last = Double(levels.count - 1)
        let ground = levels[levels.count / 2]
        let dark = levels[Int((last * 0.005).rounded())]
        let light = levels[Int((last * 0.995).rounded())]
        let lightRatio = (light + 0.05) / (ground + 0.05)
        let darkRatio = (ground + 0.05) / (dark + 0.05)
        let lightInk = lightRatio >= darkRatio
        return Reading(ratio: max(lightRatio, darkRatio), ink: lightInk ? "light" : "dark")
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
