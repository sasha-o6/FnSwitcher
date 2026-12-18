import AppKit
import Carbon
import FnSwitchCore

/// Wires the event tap, the sequencer and the input sources together.
@MainActor
final class AppController: NSObject, NSApplicationDelegate {
    private let defaults = UserDefaults.standard
    private(set) var timing: Timing
    private var sequencer: SwitchSequencer
    private let tap: EventTap
    private let sources = InputSourceStore()
    private var statusMenu: StatusMenu?
    private var permissionTimer: Timer?

    override init() {
        defaults.register(defaults: ["enabled": true, "tapMaxDuration": 0.300, "multiTapWindow": 0.350])
        timing = Timing(tapMaxDuration: defaults.double(forKey: "tapMaxDuration"),
                        multiTapWindow: defaults.double(forKey: "multiTapWindow"))
        sequencer = SwitchSequencer(mru: defaults.stringArray(forKey: "mru") ?? [], multiTapWindow: timing.multiTapWindow)
        tap = EventTap(tapMaxDuration: timing.tapMaxDuration)
        super.init()
    }

    // MARK: State for the menu

    var isEnabled: Bool { defaults.bool(forKey: "enabled") }
    var hasPermission: Bool { CGPreflightListenEventAccess() }
    var currentSourceName: String? { sources.currentName() }

    /// Non-nil when the system Globe key action is not "Do Nothing" (it would switch a second time).
    /// AppleFnUsageType: 0 = Do Nothing, 1 = Change Input Source, 2 = Emoji & Symbols, 3 = Dictation.
    var globeKeyWarning: String? {
        guard let value = UserDefaults(suiteName: "com.apple.HIToolbox")?.object(forKey: "AppleFnUsageType") as? Int,
              value != 0 else { return nil }
        return "🌐 key is not set to “Do Nothing” in Keyboard settings"
    }

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        tap.onTap = { [weak self] t in self?.handleTap(at: t) }
        reloadSources()
        let center = DistributedNotificationCenter.default()
        center.addObserver(self, selector: #selector(selectedSourceChanged),
                           name: .init(kTISNotifySelectedKeyboardInputSourceChanged as String),
                           object: nil, suspensionBehavior: .deliverImmediately)
        center.addObserver(self, selector: #selector(enabledSourcesChanged),
                           name: .init(kTISNotifyEnabledKeyboardInputSourcesChanged as String),
                           object: nil, suspensionBehavior: .deliverImmediately)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(didWake),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
        statusMenu = StatusMenu(controller: self, revealIcon: !launchedAsLoginItem())
        if !hasPermission { CGRequestListenEventAccess() }
        updateTap()
    }

    /// Opening the app again (Finder, Spotlight, `open`) while it runs reveals a hidden icon.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        statusMenu?.setIconHidden(false)
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) { updateTap() }

    /// Login-item launches keep a hidden icon hidden; any other launch reveals it.
    /// If this cannot be detected, the icon is shown (fails visible).
    private func launchedAsLoginItem() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == AEEventID(kAEOpenApplication) else { return false }
        return event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }

    // MARK: Switching

    private func handleTap(at t: Nanos) {
        guard isEnabled, let id = sequencer.tap(at: t) else { return }
        sources.select(id)
        // Each tap schedules a check; expire(at:) only commits once the window really elapsed.
        DispatchQueue.main.asyncAfter(deadline: .now() + timing.multiTapWindow) { [weak self] in
            guard let self, self.sequencer.expire(at: monotonicNow()) else { return }
            self.saveMRU()
        }
    }

    @objc private func selectedSourceChanged() {
        guard let id = sources.currentID() else { return }
        sequencer.selectionChanged(to: id) // echoes of our own selections are ignored inside
        saveMRU()
    }

    @objc private func enabledSourcesChanged() { reloadSources() }

    @objc private func didWake() {
        tap.resetDetector()
        updateTap()
    }

    private func reloadSources() {
        sources.reload()
        sequencer.sourcesChanged(sources.ids)
        if let id = sources.currentID() { sequencer.selectionChanged(to: id) }
        saveMRU()
    }

    private func saveMRU() { defaults.set(sequencer.mru, forKey: "mru") }

    // MARK: Settings

    func setEnabled(_ on: Bool) {
        defaults.set(on, forKey: "enabled")
        updateTap()
    }

    func apply(_ newTiming: Timing) {
        timing = newTiming
        defaults.set(newTiming.tapMaxDuration, forKey: "tapMaxDuration")
        defaults.set(newTiming.multiTapWindow, forKey: "multiTapWindow")
        tap.setTapMax(newTiming.tapMaxDuration)
        sequencer.window = Timing.nanos(newTiming.multiTapWindow)
    }

    /// Disabled = no tap at all, so nothing is observed. Without permission, retry every 3 s.
    private func updateTap() {
        guard isEnabled else {
            tap.uninstall()
            setRetryTimer(false)
            return
        }
        setRetryTimer(!tap.install())
    }

    private func setRetryTimer(_ on: Bool) {
        if !on {
            permissionTimer?.invalidate()
            permissionTimer = nil
        } else if permissionTimer == nil {
            permissionTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.updateTap() }
            }
        }
    }
}
