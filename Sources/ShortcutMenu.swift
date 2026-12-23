import AppKit
import Carbon

extension AppDelegate {
    func bind(_ shortcut: Shortcut, id: UInt32) -> Bool {
        guard handler != nil else { return false }
        if keys[id] != nil && shortcuts[id] == shortcut { return true }
        var ref: EventHotKeyRef?
        guard RegisterEventHotKey(shortcut.code, shortcut.modifiers,
                                  EventHotKeyID(signature: 0x544C454E, id: id),
                                  GetApplicationEventTarget(), 0, &ref) == noErr, let ref else { return false }
        if let old = keys[id], UnregisterEventHotKey(old) != noErr {
            UnregisterEventHotKey(ref)
            return false
        }
        keys[id] = ref
        shortcuts[id] = shortcut
        return true
    }

    func refreshShortcuts() {
        state.captureLabel = keys[1] == nil ? "範囲を選択" : "範囲を選択　" + shortcuts[1]!.label
        if let items = NSApp.mainMenu?.items.first?.submenu?.items {
            for id in [UInt32(1), 2] {
                items[Int(id)-1].title = actionLabel(id)
            }
        }
    }

    func actionLabel(_ id: UInt32) -> String {
        let title = id == 1 ? "範囲を選択" : "クリップボードの画像を認識"
        return title + "　" + (keys[id] == nil ? "未登録" : shortcuts[id]!.label)
    }

    func shortcutMenu() -> NSMenuItem {
        let root = NSMenuItem(title: "ショートカットキー", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        root.submenu = sub
        for id in [UInt32(1), 2] {
            let item = sub.addItem(withTitle: actionLabel(id) + "…", action: #selector(editShortcut(_:)), keyEquivalent: "")
            item.tag = Int(id)
            item.target = self
        }
        return root
    }

    @objc func editShortcut(_ sender: NSMenuItem) {
        let id = UInt32(sender.tag)
        guard !editingShortcut else { return }
        editingShortcut = true
        defer { editingShortcut = false }
        let alert = NSAlert()
        alert.messageText = id == 1 ? "範囲を選択" : "クリップボードの画像を認識"
        alert.informativeText = "⌘・⌥・⌃ のいずれかと英数字またはスペースを一緒に押してください。⇧ も追加できます。"
        let save = alert.addButton(withTitle: "保存")
        save.isEnabled = false
        alert.addButton(withTitle: "キャンセル")
        alert.addButton(withTitle: "初期値に戻す")
        let display = NSTextField(labelWithString: "現在　" + shortcuts[id]!.label)
        display.frame = NSRect(x: 0, y: 0, width: 350, height: 36)
        display.font = .systemFont(ofSize: 18, weight: .medium)
        display.alignment = .center
        alert.accessoryView = display
        var candidate: Shortcut?
        NSApp.activate(ignoringOtherApps: true)
        let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.window == alert.window else { return event }
            if [kVK_Escape, kVK_Return, kVK_Tab].contains(Int(event.keyCode)) { return event }
            candidate = Shortcut.recorded(event.keyCode, event.modifierFlags)
            display.stringValue = candidate?.label ?? "別の組み合わせを押してください"
            save.isEnabled = candidate != nil
            return nil
        }
        let response = alert.runModal()
        if let monitor { NSEvent.removeMonitor(monitor) }
        if response == .alertThirdButtonReturn { candidate = .initial(id) }
        guard response != .alertSecondButtonReturn, let value = candidate else { return }
        guard value != shortcuts[id == 1 ? 2 : 1], bind(value, id: id) else {
            let error = NSAlert()
            error.messageText = "\(value.label) を登録できませんでした"
            error.informativeText = "設定は変更していません。別の組み合わせをお試しください。"
            error.runModal()
            return
        }
        value.save(id)
        refreshShortcuts()
        if !state.busy {
            state.status = "\(value.label) を登録しました。"
            state.error = false
            icon("text.viewfinder")
        }
    }
}
