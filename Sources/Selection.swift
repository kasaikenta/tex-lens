import Cocoa
import ScreenCaptureKit

/// Frozen screenshot selection stays inside TeX Lens, so dragging and Escape
/// belong to the same app and do not depend on a separate system picker process.
final class SelectionPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class SelectionView: NSView {
    let screenshot: CGImage
    let backdrop: NSImage
    var start: NSPoint?
    var selection = NSRect.zero
    let onSelect: (CGImage) -> Void
    let onCancel: () -> Void
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(frame: NSRect, screenshot: CGImage, onSelect: @escaping (CGImage) -> Void, onCancel: @escaping () -> Void) {
        self.screenshot = screenshot
        self.backdrop = NSImage(cgImage: screenshot, size: frame.size)
        self.onSelect = onSelect; self.onCancel = onCancel
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("文章や数式をドラッグで囲みます。Escでキャンセル。")
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    func drawBackdrop() {
        backdrop.draw(in: bounds, from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
    }
    override func draw(_ dirtyRect: NSRect) {
        drawBackdrop()
        NSColor.black.withAlphaComponent(0.32).setFill(); bounds.fill()
        if !selection.isEmpty {
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect: selection).addClip(); drawBackdrop()
            NSGraphicsContext.restoreGraphicsState()
            NSColor.systemMint.setStroke()
            let path = NSBezierPath(rect: selection); path.lineWidth = 2; path.stroke()
        }
        guard start == nil else { return }
        let text = "ドラッグで範囲を選択　　Esc でキャンセル"
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 16, weight: .medium), .foregroundColor: NSColor.white]
        let size = (text as NSString).size(withAttributes: attrs)
        let label = NSRect(x: max(20, (bounds.width-size.width)/2)-14, y: 38, width: size.width+28, height: 42)
        NSColor.black.withAlphaComponent(0.8).setFill()
        NSBezierPath(roundedRect: label, xRadius: 10, yRadius: 10).fill()
        (text as NSString).draw(at: NSPoint(x: label.minX+14, y: label.minY+10), withAttributes: attrs)
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func rightMouseDown(with event: NSEvent) { onCancel() }
    override func mouseDown(with event: NSEvent) {
        start = convert(event.locationInWindow, from: nil)
        selection = .zero; needsDisplay = true
    }
    override func mouseDragged(with event: NSEvent) {
        guard let first = start else { return }
        let last = convert(event.locationInWindow, from: nil)
        selection = SelectionGeometry.selection(from: first, to: last, bounds: bounds)
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        mouseDragged(with: event)
        guard selection.width >= 8, selection.height >= 8 else { start = nil; return }
        guard let rect = SelectionGeometry.pixelRect(selection: selection, viewSize: bounds.size, imageSize: CGSize(width: screenshot.width, height: screenshot.height)) else { onCancel(); return }
        guard let cropped = screenshot.cropping(to: rect) else { onCancel(); return }
        onSelect(cropped)
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onCancel() } else { super.keyDown(with: event) }
    }
}

@MainActor
final class ScreenSelection {
    private var panels: [SelectionPanel] = []
    private var cancelled = false
    var onSelect: ((CGImage) -> Void)?
    var onCancel: (() -> Void)?
    var onError: ((String) -> Void)?

    func begin() {
        cancelled = false
        Task { @MainActor in
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                var shots: [(NSScreen, CGImage)] = []
                // Take every screenshot before showing any overlay, to avoid capturing our own overlay.
                for screen in NSScreen.screens {
                    guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                          let display = content.displays.first(where: { $0.displayID == number.uint32Value }) else { continue }
                    let filter = SCContentFilter(display: display, excludingWindows: content.windows.filter { $0.owningApplication?.processID == ProcessInfo.processInfo.processIdentifier })
                    let config = SCStreamConfiguration()
                    config.width = Int(screen.frame.width * screen.backingScaleFactor)
                    config.height = Int(screen.frame.height * screen.backingScaleFactor)
                    config.showsCursor = false
                    let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                    if cancelled { return }
                    shots.append((screen, image))
                }
                guard !shots.isEmpty else { throw NSError(domain: "TeXLens", code: 1, userInfo: [NSLocalizedDescriptionKey: "撮影できるディスプレイがありません。"] ) }
                for (screen, image) in shots {
                    let panel = SelectionPanel(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
                    panel.title = "TeX Lens — 範囲選択"
                    panel.level = .screenSaver
                    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
                    panel.isReleasedWhenClosed = false
                    panel.isOpaque = true
                    let view = SelectionView(frame: NSRect(origin: .zero, size: screen.frame.size), screenshot: image,
                        onSelect: { [weak self] image in self?.finish(image) },
                        onCancel: { [weak self] in self?.finish(nil) })
                    panel.contentView = view
                    panels.append(panel)
                    panel.orderFrontRegardless()
                    if screen.frame.contains(NSEvent.mouseLocation) { panel.makeKey(); panel.makeFirstResponder(view) }
                }
                NSApp.activate(ignoringOtherApps: true)
            } catch {
                guard !cancelled else { return }
                close()
                onError?("画面を取得できません。画面収録の許可を確認してください。 \(error.localizedDescription)")
            }
        }
    }
    private func finish(_ image: CGImage?) {
        guard !cancelled else { return }
        close()
        if let image { onSelect?(image) } else { onCancel?() }
    }
    func close() {
        cancelled = true
        for panel in panels { panel.orderOut(nil); panel.close() }
        panels.removeAll()
    }
}
