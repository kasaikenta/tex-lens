import AppKit

// Opaque test page for a manual smoke test with no unrelated windows in the crop.
class TestWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { NSApp.terminate(nil) }
        else { super.keyDown(with: event) }
    }
}

@main
class TestPage: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    static func main() {
        let app = NSApplication.shared
        let delegate = TestPage()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        let screen = NSScreen.main!
        let frame = screen.frame
        window = TestWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.backgroundColor = .white
        window.title = "TeX Lens Test Page"
        let image = NSImage(contentsOf: Bundle.main.url(forResource: "mixed", withExtension: "png")!)!
        let width = min(880, frame.width * 0.75), height = width * 310/880
        let rect = NSRect(x: (frame.width - width)/2, y: (frame.height - height)/2, width: width, height: height)
        let photo = NSImageView(frame: rect)
        photo.image = image
        photo.imageScaling = .scaleProportionallyUpOrDown
        window.contentView?.addSubview(photo)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
