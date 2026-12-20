import AppKit

@main struct Icon {
    static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        for base in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let side = base * scale
                let rep = NSBitmapImageRep(
                    bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
                let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
                ctx.scaleBy(x: CGFloat(side) / 1024, y: CGFloat(side) / 1024)
                let box = CGRect(x: 100, y: 100, width: 824, height: 824)
                ctx.setFillColor(CGColor(srgbRed: 0.075, green: 0.078, blue: 0.088, alpha: 1))
                ctx.addPath(CGPath(roundedRect: box, cornerWidth: 192, cornerHeight: 192, transform: nil))
                ctx.fillPath()
                // Center the ink, excluding the font's ascent and side bearings.
                let font = NSFont(name: "PingFangSC-Semibold", size: 200)!
                let text = NSAttributedString(
                    string: "LEGION",
                    attributes: [
                        .font: font, .foregroundColor: NSColor.white,
                    ])
                let line = CTLineCreateWithAttributedString(text)
                let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
                let factor = 694 / ink.width
                ctx.translateBy(x: 512, y: 512)
                ctx.scaleBy(x: factor, y: factor)
                ctx.textMatrix = .identity
                ctx.textPosition = CGPoint(x: -ink.midX, y: -ink.midY)
                CTLineDraw(line, ctx)
                let file = "icon_\(base)x\(base)" + (scale == 2 ? "@2x" : "") + ".png"
                try rep.representation(using: .png, properties: [:])!.write(
                    to: directory.appendingPathComponent(file))
            }
        }
    }
}
