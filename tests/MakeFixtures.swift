import AppKit

// Render clear screen-sized text and an independently typeset formula.
@main
struct MakeFixtures {
    static func main() throws {
        let folder = URL(fileURLWithPath: "tests/fixtures")
        let equation = NSImage(contentsOf: folder.appendingPathComponent("gaussian.png"))!
        let page = NSImage(size: NSSize(width: 880, height: 310))
        page.lockFocus()
        NSColor.white.setFill()
        NSRect(origin: .zero, size: page.size).fill()
        let attr: [NSAttributedString.Key:Any] = [.font: NSFont.systemFont(ofSize: 30),
                                                 .foregroundColor: NSColor.black]
        ("ガウス積分は次の式で表される。" as NSString).draw(at: .init(x: 38, y: 235), withAttributes: attr)
        let ratio = 130 / equation.size.height
        let width = ratio * equation.size.width
        equation.draw(in: .init(x: (880-width)/2, y: 90, width: width, height: 130))
        ("The integral is finite." as NSString).draw(at: .init(x: 38, y: 35), withAttributes: attr)
        page.unlockFocus()
        let result = NSBitmapImageRep(data: page.tiffRepresentation!)!
        try result.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("mixed.png"))
    }
}
