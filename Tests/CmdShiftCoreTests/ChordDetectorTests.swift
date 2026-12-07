import Testing
@testable import CmdShiftCore

@Suite("ChordDetector Tests")
struct ChordDetectorTests {
    @Test("Triggers on clean Left Cmd + Left Shift press and release (Cmd first)")
    func triggersCmdThenShift() {
        let detector = ChordDetector()
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command, .shift]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command]))
        #expect(detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: []))
    }

    @Test("Triggers on clean Left Shift + Left Cmd press and release (Shift first)")
    func triggersShiftThenCmd() {
        let detector = ChordDetector()
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.shift]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: [.command, .shift]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: [.shift]))
        #expect(detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: []))
    }

    @Test("Does not trigger when a non-modifier key is pressed (e.g. Cmd+Shift+Z)")
    func ignoresShortcutWithKeyDown() {
        let detector = ChordDetector()
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command, .shift]))
        detector.handleNonModifierKeyDown()
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: []))
    }

    @Test("Triggers when Command emits 0x36 (e.g. remapped or external keyboard) + Left Shift")
    func triggersCommand0x36WithLeftShift() {
        let detector = ChordDetector()
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.rightCommand, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command, .shift]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.rightCommand, flags: [.shift]))
        #expect(detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: []))
    }

    @Test("Does not trigger when Right Shift is used")
    func ignoresRightShift() {
        let detector = ChordDetector()
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.rightShift, flags: [.command, .shift]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.rightShift, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: []))
    }

    @Test("Does not trigger when Option or Control is also pressed")
    func ignoresExtraModifiers() {
        let detector = ChordDetector()
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command, .shift]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftOption, flags: [.command, .shift, .option]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftOption, flags: [.command, .shift]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: []))
    }

    @Test("Does not trigger on mouse click during chord")
    func ignoresMouseDown() {
        let detector = ChordDetector()
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command, .shift]))
        detector.handleMouseDown()
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: []))
    }

    @Test("Recovers cleanly for next chord after an invalidated chord")
    func recoversAfterInvalidation() {
        let detector = ChordDetector()
        // Invalidated chord
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command, .shift]))
        detector.handleNonModifierKeyDown()
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: []))

        // Clean chord afterwards
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: [.command]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command, .shift]))
        #expect(!detector.handleFlagsChanged(keyCode: KeyCode.leftShift, flags: [.command]))
        #expect(detector.handleFlagsChanged(keyCode: KeyCode.leftCommand, flags: []))
    }
}
