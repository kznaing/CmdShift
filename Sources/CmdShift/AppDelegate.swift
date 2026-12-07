import Cocoa
import CmdShiftCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let keyService = KeyEventService()
    private var statusItem: NSStatusItem!

    private var statusMenuItem: NSMenuItem!
    private var permissionMenuItem: NSMenuItem!
    private var inputMonitoringMenuItem: NSMenuItem!
    private var enabledMenuItem: NSMenuItem!
    private var launchAtLoginMenuItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupMenuBar()

        keyService.onStatusChanged = { [weak self] in
            self?.updateUI()
        }

        _ = KeyEventService.isAccessibilityGranted(prompt: true)
        _ = KeyEventService.isInputMonitoringGranted(prompt: true)
        keyService.start()
        updateUI()
    }

    func applicationWillTerminate(_ notification: Notification) {
        keyService.stop()
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateStatusIcon()

        let menu = NSMenu()

        statusMenuItem = NSMenuItem(title: "Status: Starting…", action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)

        permissionMenuItem = NSMenuItem(
            title: "Grant Accessibility Permission…",
            action: #selector(requestAccessibility),
            keyEquivalent: ""
        )
        permissionMenuItem.target = self
        menu.addItem(permissionMenuItem)

        inputMonitoringMenuItem = NSMenuItem(
            title: "Grant Input Monitoring Permission…",
            action: #selector(requestInputMonitoring),
            keyEquivalent: ""
        )
        inputMonitoringMenuItem.target = self
        menu.addItem(inputMonitoringMenuItem)

        menu.addItem(.separator())

        enabledMenuItem = NSMenuItem(
            title: "Enabled (Left ⌘ + Left ⇧ → ⌃Space)",
            action: #selector(toggleEnabled),
            keyEquivalent: "e"
        )
        enabledMenuItem.target = self
        menu.addItem(enabledMenuItem)

        launchAtLoginMenuItem = NSMenuItem(
            title: "Launch at Login",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchAtLoginMenuItem.target = self
        menu.addItem(launchAtLoginMenuItem)

        let testItem = NSMenuItem(
            title: "Test Language Switch (⌃Space)",
            action: #selector(testSwitch),
            keyEquivalent: "t"
        )
        testItem.target = self
        menu.addItem(testItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit CmdShift",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func updateUI() {
        let hasAX = KeyEventService.isAccessibilityGranted(prompt: false)
        let hasListen = KeyEventService.isInputMonitoringGranted(prompt: false)
        let isActive = keyService.isTapActive && keyService.isEnabled && hasAX && hasListen

        if !hasAX || !keyService.isTapActive {
            statusMenuItem.title = "Status: Needs Accessibility Permission"
        } else if !hasListen {
            statusMenuItem.title = "Status: Needs Input Monitoring Permission"
        } else if keyService.isEnabled {
            statusMenuItem.title = "Status: Active"
        } else {
            statusMenuItem.title = "Status: Paused"
        }

        permissionMenuItem.isHidden = hasAX && keyService.isTapActive
        inputMonitoringMenuItem.isHidden = hasListen

        enabledMenuItem.state = keyService.isEnabled ? .on : .off
        launchAtLoginMenuItem.state = isLaunchAtLoginEnabled() ? .on : .off
        updateStatusIcon(active: isActive, needsPermission: !hasAX || !hasListen || !keyService.isTapActive)
    }

    private func updateStatusIcon(active: Bool = false, needsPermission: Bool = false) {
        guard let button = statusItem.button else { return }
        let symbolName = needsPermission ? "exclamationmark.triangle" : "globe"
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "CmdShift")
        image?.isTemplate = true
        button.image = image
        button.appearsDisabled = !active && !needsPermission
    }

    private func isLaunchAtLoginEnabled() -> Bool {
        SMAppService.mainApp.status == .enabled
    }

    @objc private func requestAccessibility() {
        _ = KeyEventService.isAccessibilityGranted(prompt: true)
        KeyEventService.openAccessibilitySettings()
        keyService.start()
        updateUI()
    }

    @objc private func requestInputMonitoring() {
        _ = KeyEventService.isInputMonitoringGranted(prompt: true)
        KeyEventService.openInputMonitoringSettings()
        updateUI()
    }

    @objc private func toggleEnabled() {
        keyService.isEnabled.toggle()
        if keyService.isEnabled && !keyService.isTapActive {
            keyService.start()
        }
        updateUI()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if isLaunchAtLoginEnabled() {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could Not Update Launch at Login"
            alert.informativeText = "Make sure CmdShift.app is installed in /Applications, then try again.\n\nDetails: \(error.localizedDescription)"
            alert.alertStyle = .warning
            alert.runModal()
        }
        updateUI()
    }

    @objc private func testSwitch() {
        keyService.simulateControlSpace()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
