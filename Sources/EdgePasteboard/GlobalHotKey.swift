import Carbon.HIToolbox
import Foundation

private final class HotKeyCallbackContext: Sendable {
    let action: @MainActor @Sendable () -> Void

    init(action: @escaping @MainActor @Sendable () -> Void) {
        self.action = action
    }

    func dispatchToMainActor() {
        let action = action
        Task { @MainActor in
            action()
        }
    }
}

private func hotKeyEventHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let userData else { return OSStatus(eventNotHandledErr) }
    let context = Unmanaged<HotKeyCallbackContext>.fromOpaque(userData).takeUnretainedValue()
    context.dispatchToMainActor()
    return noErr
}

@MainActor
final class GlobalHotKey {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var callbackContext: Unmanaged<HotKeyCallbackContext>?
    private(set) var registrationStatus: OSStatus = OSStatus(eventNotHandledErr)

    init(action: @escaping @MainActor @Sendable () -> Void) {
        install(action: action)
    }

    isolated deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let eventHandlerRef { RemoveEventHandler(eventHandlerRef) }
        callbackContext?.release()
    }

    private func install(action: @escaping @MainActor @Sendable () -> Void) {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let context = Unmanaged.passRetained(HotKeyCallbackContext(action: action))
        callbackContext = context
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            hotKeyEventHandler,
            1,
            &eventType,
            context.toOpaque(),
            &eventHandlerRef
        )
        guard handlerStatus == noErr else {
            registrationStatus = handlerStatus
            return
        }

        let hotKeyID = EventHotKeyID(signature: fourCharacterCode("EPBD"), id: 1)
        registrationStatus = RegisterEventHotKey(
            UInt32(kVK_ANSI_V),
            UInt32(cmdKey | shiftKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    private func fourCharacterCode(_ value: String) -> OSType {
        value.utf8.reduce(0) { ($0 << 8) + OSType($1) }
    }
}
