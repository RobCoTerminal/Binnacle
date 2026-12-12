import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// The bring-aboard code as a picture: Core Image's QR generator at error
/// correction M, scaled up by whole pixels with no smoothing, so every module
/// stays a crisp square, in the card's own ink on its ivory (no pure white
/// in the palette). Made once per code (`BringAboardView` keeps it).
/// It carries the `/aboard` link with the invite after `#`
/// (`HarbourEndpoint.aboardLink`), so a phone without Binnacle that points
/// its Camera at it lands on the invitation page.
enum InviteCode {
    /// The code for `text`, about `side` points square on a screen of `scale`.
    static func image(for text: String, side: CGFloat, scale: CGFloat) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let plain = filter.outputImage, plain.extent.width > 0 else { return nil }
        // Black modules on white become ink on ivory: still far more contrast than a scanner needs.
        let colours = CIFilter.falseColor()
        colours.inputImage = plain
        colours.color0 = ink
        colours.color1 = ivory
        let code = colours.outputImage ?? plain
        let modules = max(1, (side * scale / code.extent.width).rounded(.down))
        let scaled = code.transformed(by: CGAffineTransform(scaleX: modules, y: modules))
        guard let cg = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg, scale: scale, orientation: .up)
    }

    /// `Palette.ink` (#1A1917) and `Palette.ivory` (#ECE3CE).
    private static let ink = CIColor(red: 0x1A / 255.0, green: 0x19 / 255.0, blue: 0x17 / 255.0)
    private static let ivory = CIColor(red: 0xEC / 255.0, green: 0xE3 / 255.0, blue: 0xCE / 255.0)
}
