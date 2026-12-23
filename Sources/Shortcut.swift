import AppKit
import Carbon

struct Shortcut: Codable, Equatable {
    let code: UInt32
    let modifiers: UInt32

    static let names: [UInt32: String] = [
        0:"A",1:"S",2:"D",3:"F",4:"H",5:"G",6:"Z",7:"X",8:"C",9:"V",11:"B",
        12:"Q",13:"W",14:"E",15:"R",16:"Y",17:"T",18:"1",19:"2",20:"3",21:"4",
        22:"6",23:"5",25:"9",26:"7",28:"8",29:"0",31:"O",32:"U",34:"I",35:"P",
        37:"L",38:"J",40:"K",45:"N",46:"M",49:"Space"
    ]
    static let flags: [(NSEvent.ModifierFlags, Int, String)] = [
        (.control, controlKey, "⌃"), (.option, optionKey, "⌥"),
        (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘")
    ]
    static func initial(_ id: UInt32) -> Shortcut {
        Shortcut(code: UInt32(kVK_ANSI_2), modifiers: UInt32(cmdKey | shiftKey | (id == 2 ? optionKey : 0)))
    }
    static func recorded(_ code: UInt16, _ flags: NSEvent.ModifierFlags) -> Shortcut? {
        let mask = Self.flags.reduce(UInt32(0)) { flags.contains($1.0) ? $0 | UInt32($1.1) : $0 }
        let value = Shortcut(code: UInt32(code), modifiers: mask)
        return value.valid ? value : nil
    }
    var valid: Bool {
        Self.names[code] != nil && modifiers & UInt32(cmdKey | optionKey | controlKey) != 0 &&
        modifiers & ~UInt32(cmdKey | optionKey | controlKey | shiftKey) == 0
    }
    var label: String {
        Self.flags.filter { modifiers & UInt32($0.1) != 0 }.map { $0.2 }.joined() + (Self.names[code] ?? "?")
    }
    static func load(_ id: UInt32, from defaults: UserDefaults = .standard) -> Shortcut {
        guard let data = defaults.data(forKey: "shortcut.\(id)"),
              let value = try? JSONDecoder().decode(Self.self, from: data), value.valid else { return initial(id) }
        return value
    }
    func save(_ id: UInt32, to defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: "shortcut.\(id)")
    }
}
