import AppKit
let folder = URL(fileURLWithPath: "build/AppIcon.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for extent in [16,32,128,256,512] {
    for scale in [1,2] {
        let side = extent * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)!
        let transform = NSAffineTransform()
        transform.scale(by: CGFloat(side) / 1024)
        transform.concat()
        let badge = NSBezierPath(roundedRect: NSRect(x: 86, y: 86, width: 852, height: 852), xRadius: 194, yRadius: 194)
        NSGradient(starting: NSColor(srgbRed: 0.03, green: 0.24, blue: 0.32, alpha: 1),
                   ending: NSColor(srgbRed: 0.04, green: 0.47, blue: 0.49, alpha: 1))!.draw(in: badge, angle: 70)
        NSColor(srgbRed: 0.53, green: 0.98, blue: 0.86, alpha: 1).setStroke()
        for _ in 0..<4 {
            let frame = NSBezierPath()
            frame.move(to: NSPoint(x: 206, y: 352))
            frame.line(to: NSPoint(x: 206, y: 270))
            frame.curve(to: NSPoint(x: 270, y: 206), controlPoint1: NSPoint(x: 206, y: 230),
                        controlPoint2: NSPoint(x: 230, y: 206))
            frame.line(to: NSPoint(x: 352, y: 206))
            frame.lineCapStyle = .round
            frame.lineWidth = 45
            frame.stroke()
            let turn = NSAffineTransform()
            turn.translateX(by: 1024, yBy: 0)
            turn.rotate(byDegrees: 90)
            turn.concat()
        }
        let glyph: NSString = "∑"
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont(name: "TimesNewRomanPS-BoldMT", size: 465)!,
                                                          .foregroundColor: NSColor.white]
        let size = glyph.size(withAttributes: attributes)
        glyph.draw(at: NSPoint(x: (1024-size.width)/2, y: (1024-size.height)/2+15), withAttributes: attributes)
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(extent)x\(extent)" + (scale == 1 ? "" : "@2x") + ".png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
