import AppKit
import Carbon

@main struct ShortcutTests {
    static func main() {
        let suite = "TeXLensTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(Shortcut.load(1, from: defaults).label == "⇧⌘2")
        precondition(Shortcut.load(2, from: defaults).label == "⌥⇧⌘2")
        precondition(Shortcut.recorded(0, [.shift]) == nil)
        precondition(Shortcut.recorded(UInt16(kVK_Escape), [.command]) == nil)
        let value = Shortcut.recorded(UInt16(kVK_ANSI_K), [.option, .control, .shift, .capsLock])!
        precondition(value.label == "⌃⌥⇧K")
        value.save(1, to: defaults)
        precondition(Shortcut.load(1, from: defaults) == value)
        precondition(Shortcut.load(2, from: defaults) == .initial(2))
        defaults.set(Data(), forKey: "shortcut.1")
        precondition(Shortcut.load(1, from: defaults) == .initial(1))
        print("Shortcut tests passed")
    }
}
