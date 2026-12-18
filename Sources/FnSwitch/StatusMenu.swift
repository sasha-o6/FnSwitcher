import AppKit
import ServiceManagement

/// Menu bar icon and menu. The menu is rebuilt each time it opens so it always shows live state.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private unowned let app: AppController
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private var settingsWindow: SettingsWindow?

    init(controller: AppController, revealIcon: Bool) {
        app = controller
        super.init()
        let image = NSImage(systemSymbolName: "globe", accessibilityDescription: "FnSwitch")
        image?.isTemplate = true
        item.button?.image = image
        menu.delegate = self
        item.menu = menu
        setIconHidden(revealIcon ? false : UserDefaults.standard.bool(forKey: "hideIcon"))
    }

    func setIconHidden(_ hidden: Bool) {
        UserDefaults.standard.set(hidden, forKey: "hideIcon")
        item.isVisible = !hidden
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        add(app.currentSourceName ?? "Unknown input source")
        add(app.hasPermission ? "Input Monitoring: allowed" : "⚠︎ Input Monitoring: not allowed")
        if let warning = app.globeKeyWarning { add("⚠︎ " + warning) }
        menu.addItem(.separator())

        add("Enabled", #selector(toggleEnabled)).state = app.isEnabled ? .on : .off
        let login = SMAppService.mainApp.status
        let loginItem = add(login == .requiresApproval ? "Launch at Login (needs approval)" : "Launch at Login",
                            #selector(toggleLaunchAtLogin))
        loginItem.state = login == .enabled ? .on : (login == .requiresApproval ? .mixed : .off)
        add("Hide Menu Bar Icon", #selector(hideIcon)).toolTip =
            "To show the icon again, open FnSwitch again from Finder, Spotlight or Launchpad."
        add("Settings…", #selector(openSettings), key: ",")
        if !app.hasPermission { add("Open Input Monitoring Settings…", #selector(openPrivacySettings)) }
        menu.addItem(.separator())
        add("Quit FnSwitch", #selector(NSApplication.terminate(_:)), key: "q").target = NSApp
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector? = nil, key: String = "") -> NSMenuItem {
        let menuItem = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        menuItem.target = self
        menuItem.isEnabled = action != nil
        return menuItem
    }

    @objc private func toggleEnabled() { app.setEnabled(!app.isEnabled) }

    @objc private func hideIcon() { setIconHidden(true) }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            log.error("Launch at Login change failed: \(error.localizedDescription)") // .private by default
            NSApp.activate()
            let alert = NSAlert(error: error)
            alert.messageText = "Could not change Launch at Login"
            alert.runModal()
        }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            settingsWindow = SettingsWindow(timing: app.timing) { [weak self] in self?.app.apply($0) }
        }
        settingsWindow?.showWindow(nil)
        settingsWindow?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    @objc private func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }
}
