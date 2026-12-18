import Carbon.HIToolbox

/// システム全体で効くショートカット。
/// キー入力を監視せず OS からの通知だけで動くので、待機中の CPU を使わず、アクセシビリティ権限も要らない。
/// アプリの終了まで生かしておく前提で、登録解除は持たない。
@MainActor
final class HotKey {
    private static var actions: [UInt32: () -> Void] = [:]
    private static var handlerInstalled = false

    private var ref: EventHotKeyRef?

    init?(id: UInt32, keyCode: UInt32, modifiers: UInt32, action: @escaping () -> Void) {
        guard Self.installHandler() else { return nil }
        let hotKeyID = EventHotKeyID(signature: 0x5052_4D54, id: id)  // "PRMT"
        guard RegisterEventHotKey(
            keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref) == noErr
        else { return nil }
        Self.actions[id] = action
    }

    private static func installHandler() -> Bool {
        if handlerInstalled { return true }
        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard status == noErr else { return status }
            let key = id.id
            MainActor.assumeIsolated { HotKey.actions[key]?() }
            return noErr
        }, 1, &spec, nil, nil)
        handlerInstalled = status == noErr
        return handlerInstalled
    }
}
