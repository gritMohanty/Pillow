import AppKit

// Finder draws the actual app icons and labels over this background.
for scale in 1...2 {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 690 * scale, pixelsHigh: 390 * scale,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    NSColor(srgbRed: 0.978, green: 0.971, blue: 0.94, alpha: 1).setFill()
    NSRect(x: 0, y: 0, width: 690, height: 390).fill()
    let pine = NSColor(srgbRed: 0.18, green: 0.36, blue: 0.27, alpha: 1)
    let ink = NSColor(white: 0.15, alpha: 1)
    func line(_ text: String, y: CGFloat, font: NSFont, color: NSColor) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let size = text.size(withAttributes: attrs)
        text.draw(at: NSPoint(x: (690 - size.width) / 2, y: y), withAttributes: attrs)
    }
    line("Install Pillow", y: 312, font: NSFont(name: "Courier-Bold", size: 32)!, color: ink)
    line("Drag Pillow to Applications.", y: 281, font: .systemFont(ofSize: 17), color: pine)
    line("Dictation Lab is optional. Drag it across for voice settings and speech tests.",
         y: 44, font: .systemFont(ofSize: 14), color: pine)
    pine.setStroke()
    let arrow = NSBezierPath()
    arrow.lineWidth = 3
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.move(to: NSPoint(x: 402, y: 198))
    arrow.line(to: NSPoint(x: 458, y: 198))
    arrow.move(to: NSPoint(x: 445, y: 211))
    arrow.line(to: NSPoint(x: 458, y: 198))
    arrow.line(to: NSPoint(x: 445, y: 185))
    arrow.stroke()
    NSGraphicsContext.current = nil
    let name = scale == 1 ? "install.png" : "install@2x.png"
    let folder = URL(fileURLWithPath: CommandLine.arguments[1])
    try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
}
