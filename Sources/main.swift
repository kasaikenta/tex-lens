import AppKit
import Carbon
import ServiceManagement
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let state = ViewState()
    let feedback = Feedback()
    let menu = NSMenu()
    var status: NSStatusItem!
    var window: NSWindow!
    var selection: ScreenSelection?
    var activeTask: Process?
    var deadline: DispatchWorkItem?
    var keys: [UInt32: EventHotKeyRef] = [:]
    var shortcuts: [UInt32: Shortcut] = [1: .load(1), 2: .load(2)]
    var editingShortcut = false
    var handler: EventHandlerRef?
    var previousApp: NSRunningApplication?
    var observer: NSObjectProtocol?
    let login = SMAppService.mainApp

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        menu.delegate = self
        menu.autoenablesItems = false
        status.menu = menu
        buildWindow()
        registerHotKeys()
        refreshShortcuts()
        icon("text.viewfinder")
        previousApp = NSWorkspace.shared.frontmostApplication
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            if let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
               app.processIdentifier != ProcessInfo.processInfo.processIdentifier {
                MainActor.assumeIsolated { self?.previousApp = app }
            }
        }
        if CommandLine.arguments.contains("--enable-login"), login.status == .notRegistered {
            toggleLogin()
        }
        state.loginEnabled = login.status == .enabled
        if let missing = [UInt32(1), 2].first(where: { keys[$0] == nil }) {
            failure("\(shortcuts[missing]!.label) を登録できませんでした。メニューの「ショートカットキー」で変更できます。")
        } else if CommandLine.arguments.contains("--show") {
            show()
        }
    }

    func icon(_ name: String) {
        status.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "TeX Lens")
        status.button?.toolTip = "TeX Lens　" + state.status
    }

    func registerHotKeys() {
        let callback: EventHandlerUPP = { _, event, ptr in
            guard let ptr, let event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                  id.signature == 0x544C454E else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<AppDelegate>.fromOpaque(ptr).takeUnretainedValue()
            let key = id.id
            DispatchQueue.main.async {
                guard !owner.editingShortcut else { NSSound.beep(); return }
                if key == 1 { owner.capture() } else { owner.readClipboard() }
            }
            return noErr
        }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        guard InstallEventHandler(GetApplicationEventTarget(), callback, 1, &type,
                                  Unmanaged.passUnretained(self).toOpaque(), &handler) == noErr else { return }
        for id in [UInt32(1), 2] { _ = bind(shortcuts[id]!, id: id) }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector?, _ symbol: String = "", enabled: Bool = true,
                 key: String = "", modifiers: NSEvent.ModifierFlags = .command) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            item.target = self
            item.isEnabled = enabled && action != nil
            if !symbol.isEmpty { item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
        }
        add("TeX Lens    ·    GLM-OCR", nil)
        add(actionLabel(1), #selector(capture), "viewfinder", enabled: !state.busy)
        add(actionLabel(2), #selector(readClipboard), "doc.on.clipboard", enabled: !state.busy)
        add("画像を開く…", #selector(openFile), "photo", enabled: !state.busy, key: "o")
        if activeTask != nil { add("認識を中止", #selector(cancel), "xmark.circle") }
        menu.addItem(.separator())
        add("認識結果を表示・編集…", #selector(show), "square.and.pencil", key: ",")
        add("もう一度コピー", #selector(copyResult), "doc.on.doc", enabled: !state.text.isEmpty && !state.busy)
        menu.addItem(.separator())
        for mode in RecognitionMode.allCases {
            add(mode.rawValue, #selector(changeMode(_:)), enabled: !state.busy)
            menu.items.last?.state = mode == state.mode ? .on : .off
        }
        menu.addItem(.separator())
        menu.addItem(shortcutMenu())
        add(login.status == .requiresApproval ? "ログイン項目の許可が必要です…" : "ログイン時に起動", #selector(toggleLogin))
        menu.items.last?.state = login.status == .enabled ? .on : .off
        add("画面収録の設定…", #selector(settings))
        add("TeX Lens を終了", #selector(quit), key: "q")
    }

    @objc func toggleLogin() {
        defer { state.loginEnabled = login.status == .enabled }
        do {
            switch login.status {
            case .enabled: try login.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try login.register()
            }
        } catch { failure("ログイン時の起動設定を変更できません。\(error.localizedDescription)") }
    }
    @objc func changeMode(_ item: NSMenuItem) {
        if let mode = RecognitionMode(rawValue: item.title) { state.mode = mode }
    }

    func buildWindow() {
        let view = ReviewView(state: state, capture: { [weak self] in self?.capture() },
                              fromClipboard: { [weak self] in self?.readClipboard() },
                              openFile: { [weak self] in self?.openFile() },
                              copy: { [weak self] in self?.copyResult() },
                              settings: { [weak self] in self?.settings() },
                              toggleLogin: { [weak self] in self?.toggleLogin() })
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 685, height: 650),
                          styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: view)
        window.title = "TeX Lens"
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 625, height: 590)
        window.center()
        let bar = NSMenu()
        let application = NSMenu()
        bar.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = application
        application.addItem(withTitle: actionLabel(1), action: #selector(capture), keyEquivalent: "").target = self
        application.addItem(withTitle: actionLabel(2), action: #selector(readClipboard), keyEquivalent: "").target = self
        application.addItem(.separator())
        application.addItem(withTitle: "TeX Lens を終了", action: #selector(quit), keyEquivalent: "q").target = self
        let edit = NSMenu(title: "編集")
        bar.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        for (title, action, key) in [("元に戻す", Selector(("undo:")), "z"), ("カット", #selector(NSText.cut(_:)), "x"),
                                      ("コピー", #selector(NSText.copy(_:)), "c"), ("ペースト", #selector(NSText.paste(_:)), "v"),
                                      ("すべてを選択", #selector(NSText.selectAll(_:)), "a"),
                                      ("閉じる", #selector(NSWindow.performClose(_:)), "w")] {
            edit.addItem(withTitle: title, action: action, keyEquivalent: key)
        }
        NSApp.mainMenu = bar
    }

    @objc func show() {
        state.loginEnabled = login.status == .enabled
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    @objc func settings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
    @objc func capture() {
        guard !state.busy else { NSSound.beep(); return }
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            state.permissionNeeded = true
            failure("「画面収録」で TeX Lens を許可して再起動してください。\n許可なしで使う場合は ⌃⇧⌘4 で撮影し、メニューからクリップボードの画像を認識できます。")
            return
        }
        feedback.hide()
        state.busy = true
        state.error = false
        state.permissionNeeded = false
        state.status = "範囲をドラッグで選択します。Esc でキャンセルできます。"
        window.orderOut(nil)
        if NSApp.isActive { previousApp?.activate(options: []) }
        let picker = ScreenSelection()
        selection = picker
        picker.onSelect = { [weak self] image in
            guard let self else { return }
            self.selection = nil
            self.previousApp?.activate(options: [])
            self.recognize(image, count: NSPasteboard.general.changeCount)
        }
        picker.onCancel = { [weak self] in
            guard let self else { return }
            self.selection = nil
            self.previousApp?.activate(options: [])
            self.state.busy = false
            self.state.status = "範囲選択をキャンセルしました。"
            self.icon("text.viewfinder")
        }
        picker.onError = { [weak self] message in
            self?.selection = nil
            self?.state.permissionNeeded = true
            self?.failure(message)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.selection?.begin() }
    }
    @objc func readClipboard() {
        guard !state.busy else { NSSound.beep(); return }
        let board = NSPasteboard.general, count = board.changeCount
        guard let image = NSImage(pasteboard: board)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            failure("画像がありません。⌃⇧⌘4 で画面を囲んでから 「クリップボードの画像を認識」を選んでください。")
            return
        }
        recognize(image, count: count)
    }
    @objc func openFile() {
        guard !state.busy else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .heic, .bmp, .webP]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let image = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            failure("画像を開けません。別の画像をお試しください。")
            return
        }
        recognize(image, count: NSPasteboard.general.changeCount)
    }

    func recognize(_ image: CGImage, count: Int) {
        state.busy = true
        state.error = false
        state.permissionNeeded = false
        state.preview = NSImage(cgImage: image, size: .zero)
        state.text = ""
        state.seconds = nil
        state.status = "この Mac で認識しています…"
        icon("ellipsis.circle")
        feedback.show("認識中…", symbol: "text.viewfinder", persistent: true)
        let task = Process(), start = Date(), mode = state.mode
        activeTask = task
        let executable = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/llama-mtmd-cli")
        let timeout = DispatchWorkItem { [weak self] in
            guard let self, self.activeTask === task else { return }
            self.stop()
            self.failure("認識に時間がかかっています。範囲を小さくしてください。")
        }
        deadline = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 90, execute: timeout)
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try LocalOCR.run(image, mode: mode, executable: executable, task: task) }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.activeTask === task else { return }
                self.deadline?.cancel()
                self.activeTask = nil
                self.state.busy = false
                do {
                    self.state.text = try result.get()
                    self.state.seconds = -start.timeIntervalSinceNow
                    if try Clipboard.copy(self.state.text, ifUnchanged: count) {
                        self.copied()
                    } else {
                        self.state.status = "別のコピーを保持しました。認識結果はここからコピーできます。"
                        self.icon("text.viewfinder")
                        self.feedback.show("クリップボードが変わりました。結果はメニューから開けます。", symbol: "info.circle")
                    }
                } catch { self.failure(error.localizedDescription) }
            }
        }
    }
    func copied() {
        state.error = false
        state.status = "コピーしました。⌘V で貼り付けられます。"
        icon("checkmark.circle.fill")
        feedback.show("コピーしました　⌘V で貼り付け", symbol: "checkmark.circle.fill")
        DispatchQueue.main.asyncAfter(deadline: .now()+2) { [weak self] in
            if let self, !self.state.busy && !self.state.error { self.icon("text.viewfinder") }
        }
    }
    @objc func copyResult() {
        do { try Clipboard.copy(state.text); copied() }
        catch { failure(error.localizedDescription) }
    }
    func failure(_ message: String) {
        state.busy = false
        state.error = true
        state.status = message
        feedback.hide()
        icon("exclamationmark.circle")
        show()
    }
    func stop() {
        deadline?.cancel()
        if let task = activeTask, task.isRunning { task.terminate() }
        activeTask = nil
        feedback.hide()
    }
    @objc func cancel() {
        stop()
        state.busy = false
        state.status = "認識を中止しました。"
        icon("text.viewfinder")
    }
    @objc func quit() { NSApp.terminate(nil) }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool { show(); return true }
    func applicationWillTerminate(_ notification: Notification) {
        stop()
        selection?.close()
        for key in keys.values { UnregisterEventHotKey(key) }
        if let handler { RemoveEventHandler(handler) }
        if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    }
}
let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.run()
