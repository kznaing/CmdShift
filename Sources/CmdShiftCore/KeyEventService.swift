import ApplicationServices
import Carbon
import Cocoa
import Foundation

@MainActor
public final class KeyEventService {
    public static let syntheticEventTag: Int64 = 0x4353_4846 // "CSHF"

    private let detector = ChordDetector()
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var retryTimer: Timer?

    public var isEnabled: Bool = true {
        didSet {
            if !isEnabled {
                detector.reset()
            }
        }
    }

    public private(set) var isTapActive: Bool = false
    private var previousInputSourceID: String?
    private var currentInputSourceID: String?
    public var onStatusChanged: (() -> Void)?
    public var onTriggered: (() -> Void)?

    public init() {}

    private static func log(_ message: String) {
        let logDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs")
        let logFile = logDir.appendingPathComponent("CmdShift.log")
        let line = "[\(ISO8601DateFormatter().string(from: Date()))] \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        if FileManager.default.fileExists(atPath: logFile.path) {
            if let handle = try? FileHandle(forWritingTo: logFile) {
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
                try? handle.close()
            }
        } else {
            try? FileManager.default.createDirectory(at: logDir, withIntermediateDirectories: true)
            try? data.write(to: logFile)
        }
    }

    public static func isAccessibilityGranted(prompt: Bool = false) -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    public static func isInputMonitoringGranted(prompt: Bool = false) -> Bool {
        if CGPreflightListenEventAccess() {
            return true
        }
        if prompt {
            return CGRequestListenEventAccess()
        }
        return false
    }

    public static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    public static func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    public func start() {
        guard eventTap == nil else { return }

        let axGranted = Self.isAccessibilityGranted(prompt: false)
        let listenGranted = CGPreflightListenEventAccess()
        Self.log("start() called: AXIsProcessTrusted=\(axGranted), ListenEventAccess=\(listenGranted)")

        let mask: CGEventMask =
            (1 << CGEventType.flagsChanged.rawValue) |
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue) |
            (1 << CGEventType.otherMouseDown.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: KeyEventService.eventTapCallback,
            userInfo: userInfo
        ) else {
            Self.log("CGEvent.tapCreate FAILED (returned nil)")
            isTapActive = false
            onStatusChanged?()
            scheduleRetryIfNeeded()
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        eventTap = tap
        runLoopSource = source
        isTapActive = true
        retryTimer?.invalidate()
        retryTimer = nil
        Self.log("CGEvent.tapCreate SUCCEEDED; tap enabled")
        onStatusChanged?()
    }

    public func stop() {
        retryTimer?.invalidate()
        retryTimer = nil

        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            }
            CFMachPortInvalidate(tap)
        }

        eventTap = nil
        runLoopSource = nil
        isTapActive = false
        detector.reset()
        onStatusChanged?()
    }

    private func scheduleRetryIfNeeded() {
        guard retryTimer == nil else { return }
        retryTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.eventTap == nil && Self.isAccessibilityGranted(prompt: false) {
                    self.start()
                }
            }
        }
    }

    public func simulateControlSpace() {
        if switchInputSourceViaTIS() {
            onTriggered?()
            return
        }

        guard let source = CGEventSource(stateID: .hidSystemState) else { return }

        guard
            let ctrlDown = CGEvent(keyboardEventSource: source, virtualKey: KeyCode.leftControl, keyDown: true),
            let spaceDown = CGEvent(keyboardEventSource: source, virtualKey: KeyCode.space, keyDown: true),
            let spaceUp = CGEvent(keyboardEventSource: source, virtualKey: KeyCode.space, keyDown: false),
            let ctrlUp = CGEvent(keyboardEventSource: source, virtualKey: KeyCode.leftControl, keyDown: false)
        else {
            return
        }

        ctrlDown.flags = .maskControl
        spaceDown.flags = .maskControl
        spaceUp.flags = .maskControl
        ctrlUp.flags = []

        for event in [ctrlDown, spaceDown, spaceUp, ctrlUp] {
            event.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
            event.post(tap: .cghidEventTap)
        }

        Self.log("Posted synthetic Control+Space CGEvent fallback")
        onTriggered?()
    }

    private func switchInputSourceViaTIS() -> Bool {
        let filter = [
            kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource as Any,
            kTISPropertyInputSourceIsSelectCapable: true
        ] as CFDictionary

        guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource],
              list.count >= 2,
              let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue()
        else {
            Self.log("TISCreateInputSourceList returned <2 sources")
            return false
        }

        let currentID = inputSourceID(current)
        if let currentID, currentID != currentInputSourceID {
            previousInputSourceID = currentInputSourceID
            currentInputSourceID = currentID
        }

        let target: TISInputSource
        if let prevID = previousInputSourceID,
           prevID != currentID,
           let prevSource = list.first(where: { inputSourceID($0) == prevID }) {
            target = prevSource
        } else if let currentIndex = list.firstIndex(where: { inputSourceID($0) == currentID }) {
            target = list[(currentIndex + 1) % list.count]
        } else {
            target = list[0]
        }

        let status = TISSelectInputSource(target)
        let targetID = inputSourceID(target) ?? "unknown"
        Self.log("TISSelectInputSource(\(targetID)) status=\(status) (from \(currentID ?? "unknown"))")
        if status == noErr {
            previousInputSourceID = currentID
            currentInputSourceID = targetID
            return true
        }
        return false
    }

    private func inputSourceID(_ source: TISInputSource) -> String? {
        guard let rawPtr = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else {
            return nil
        }
        return Unmanaged<CFString>.fromOpaque(rawPtr).takeUnretainedValue() as String
    }

    private func handleEvent(
        type: CGEventType,
        userData: Int64,
        keyCode: UInt16,
        flags: ModifierFlags
    ) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            Self.log("Event tap disabled (\(type.rawValue)); re-enabling")
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            detector.reset()
            return
        }

        guard isEnabled else { return }

        if userData == Self.syntheticEventTag {
            return
        }

        switch type {
        case .flagsChanged:
            if detector.handleFlagsChanged(keyCode: keyCode, flags: flags) {
                Self.log("Chord triggered! (keyCode=\(keyCode))")
                simulateControlSpace()
            }
        case .keyDown:
            detector.handleNonModifierKeyDown()
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            detector.handleMouseDown()
        default:
            break
        }
    }

    private static func convertFlags(_ cgFlags: CGEventFlags) -> ModifierFlags {
        var flags: ModifierFlags = []
        if cgFlags.contains(.maskCommand) { flags.insert(.command) }
        if cgFlags.contains(.maskShift) { flags.insert(.shift) }
        if cgFlags.contains(.maskControl) { flags.insert(.control) }
        if cgFlags.contains(.maskAlternate) { flags.insert(.option) }
        if cgFlags.contains(.maskSecondaryFn) { flags.insert(.fn) }
        if cgFlags.contains(.maskAlphaShift) { flags.insert(.capsLock) }
        return flags
    }

    private static let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else { return Unmanaged.passUnretained(event) }
        let userData = event.getIntegerValueField(.eventSourceUserData)
        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = KeyEventService.convertFlags(event.flags)
        let service = Unmanaged<KeyEventService>.fromOpaque(userInfo).takeUnretainedValue()
        MainActor.assumeIsolated {
            service.handleEvent(type: type, userData: userData, keyCode: keyCode, flags: flags)
        }
        return Unmanaged.passUnretained(event)
    }
}
