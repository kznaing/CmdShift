import Foundation

public struct ModifierFlags: OptionSet, Sendable {
    public let rawValue: UInt64

    public init(rawValue: UInt64) {
        self.rawValue = rawValue
    }

    public static let command = ModifierFlags(rawValue: 1 << 0)
    public static let shift = ModifierFlags(rawValue: 1 << 1)
    public static let control = ModifierFlags(rawValue: 1 << 2)
    public static let option = ModifierFlags(rawValue: 1 << 3)
    public static let fn = ModifierFlags(rawValue: 1 << 4)
    public static let capsLock = ModifierFlags(rawValue: 1 << 5)
}

public enum KeyCode {
    public static let leftCommand: UInt16 = 0x37
    public static let rightCommand: UInt16 = 0x36
    public static let leftShift: UInt16 = 0x38
    public static let rightShift: UInt16 = 0x3C
    public static let leftOption: UInt16 = 0x3A
    public static let rightOption: UInt16 = 0x3D
    public static let leftControl: UInt16 = 0x3B
    public static let rightControl: UInt16 = 0x3E
    public static let capsLock: UInt16 = 0x39
    public static let function: UInt16 = 0x3F
    public static let space: UInt16 = 0x31
}

/// Detects a clean Left Command + Left Shift press-and-release chord
/// without interfering with Cmd+Shift+<key> shortcuts or other modifiers.
public final class ChordDetector {
    private var leftCmdDown = false
    private var leftShiftDown = false
    private var bothWereDown = false
    private var chordInvalidated = false

    public init() {}

    public func reset() {
        leftCmdDown = false
        leftShiftDown = false
        bothWereDown = false
        chordInvalidated = false
    }

    public func handleNonModifierKeyDown() {
        if leftCmdDown || leftShiftDown || bothWereDown {
            chordInvalidated = true
            bothWereDown = false
        }
    }

    public func handleMouseDown() {
        if leftCmdDown || leftShiftDown || bothWereDown {
            chordInvalidated = true
            bothWereDown = false
        }
    }

    /// Processes a modifier flagsChanged event.
    /// Returns `true` when a clean Command + Left Shift chord completes on release.
    /// Accepts both 0x37 and 0x36 for Command since some keyboards/remappings emit 0x36 for Left Command.
    public func handleFlagsChanged(keyCode: UInt16, flags: ModifierFlags) -> Bool {
        switch keyCode {
        case KeyCode.leftCommand, KeyCode.rightCommand:
            leftCmdDown = flags.contains(.command)
        case KeyCode.leftShift:
            leftShiftDown = flags.contains(.shift)
        default:
            // Any other modifier key (Right Shift, Ctrl, Opt, Fn, CapsLock)
            // invalidates the Command + Left Shift chord.
            chordInvalidated = true
            bothWereDown = false
        }

        if flags.contains(.control) || flags.contains(.option) || flags.contains(.fn) {
            chordInvalidated = true
            bothWereDown = false
        }

        if leftCmdDown && leftShiftDown && !chordInvalidated {
            bothWereDown = true
        }

        if !leftCmdDown && !leftShiftDown {
            let shouldTrigger = bothWereDown && !chordInvalidated
            bothWereDown = false
            chordInvalidated = false
            return shouldTrigger
        }

        return false
    }
}
