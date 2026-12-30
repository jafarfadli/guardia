import Carbon.HIToolbox

// A global keyboard shortcut that needs no permission (no Accessibility, no Input Monitoring):
// a Carbon hot key is delivered to the app that registered it, whatever app is in front, a
// full-screen one included. Guardia uses ⌘Space to open the island, or ⌃Space while macOS keeps
// ⌘Space for Spotlight (scripts/spotlight-key.sh swaps the two).
final class Hotkey {
    private var ref: EventHotKeyRef?
    private static var actions: [UInt32: () -> Void] = [:]
    private static var installed = false

    init(keyCode: Int, modifiers: Int, id: UInt32, action: @escaping () -> Void) {
        Hotkey.install()
        Hotkey.actions[id] = action
        let hid = EventHotKeyID(signature: OSType(0x4752_4449), id: id) // "GRDI"
        RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hid, GetApplicationEventTarget(), 0, &ref)
    }

    deinit { if let ref { UnregisterEventHotKey(ref) } }

    /// False when another app already holds the combination.
    var registered: Bool { ref != nil }

    /// Does macOS use this combination itself (System Settings › Keyboard Shortcuts)? Its own win
    /// over an app's, silently, so it has to be asked first.
    static func takenBySystem(keyCode: Int, modifiers: Int) -> Bool {
        var out: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&out) == noErr, let list = out?.takeRetainedValue() as? [[String: Any]] else { return false }
        return list.contains { k in
            (k[kHISymbolicHotKeyEnabled as String] as? Bool) == true && (k[kHISymbolicHotKeyCode as String] as? Int) == keyCode
                && ((k[kHISymbolicHotKeyModifiers as String] as? Int) ?? 0) & (cmdKey | controlKey | optionKey | shiftKey) == modifiers
        }
    }

    private static func install() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hid = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &hid)
            let id = hid.id
            DispatchQueue.main.async { Hotkey.actions[id]?() }
            return noErr
        }, 1, &spec, nil, nil)
    }
}
