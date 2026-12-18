import CoreGraphics
import FnSwitchCore
import Foundation

/// Monotonic clock shared by the tap and the multi-tap timer (does not jump with wall-clock changes).
func monotonicNow() -> Nanos { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }

/// Listen-only session event tap. It never modifies, delays or drops events.
/// From each event it derives one of: Fn down, Fn up, "something else happened".
@MainActor
final class EventTap {
    var onTap: ((Nanos) -> Void)?
    private var detector: FnTapDetector
    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private var loggedReenable = false

    init(tapMaxDuration: Double) {
        detector = FnTapDetector(tapMaxDuration: tapMaxDuration)
    }

    var isInstalled: Bool { port != nil }
    func setTapMax(_ seconds: Double) { detector.tapMax = Timing.nanos(seconds) }
    func resetDetector() { detector.reset() }

    /// Returns false if Input Monitoring is not granted or the tap could not be created.
    func install() -> Bool {
        if port != nil { return true }
        guard CGPreflightListenEventAccess() else { return false }
        let kinds: [CGEventType] = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        // Raw type 14 = NX_SYSDEFINED: media, brightness and volume keys (no CGEventType case exists).
        let mask = kinds.reduce(CGEventMask(1) << 14) { $0 | (CGEventMask(1) << $1.rawValue) }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
            eventsOfInterest: mask, callback: tapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            log.error("CGEvent.tapCreate failed")
            return false
        }
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        self.port = port
        self.source = source
        log.info("Event tap installed")
        return true
    }

    func uninstall() {
        guard let port else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        CFMachPortInvalidate(port)
        self.port = nil
        source = nil
        detector.reset()
        log.info("Event tap removed")
    }

    /// Runs inside the tap callback: classify, feed the detector, and dispatch only when a tap completes.
    fileprivate func handle(_ type: CGEventType, _ event: CGEvent) {
        let input: TapInput
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            detector.reset()
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            if !loggedReenable {
                loggedReenable = true
                log.notice("Event tap was disabled by the system; re-enabled")
            }
            return
        case .flagsChanged where event.getIntegerValueField(.keyboardEventKeycode) == 63: // kVK_Function
            input = event.flags.contains(.maskSecondaryFn) ? .fnDown : .fnUp
        default:
            input = .other // the key code is compared above and never stored
        }
        let now = monotonicNow()
        if detector.handle(input, at: now) {
            DispatchQueue.main.async { [weak self] in self?.onTap?(now) }
        }
    }
}

/// C callback. The run loop source is on the main run loop, so this always runs on the main thread.
private func tapCallback(
    _: CGEventTapProxy, type: CGEventType, event: CGEvent, refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    if let refcon {
        let tap = Unmanaged<EventTap>.fromOpaque(refcon).takeUnretainedValue()
        MainActor.assumeIsolated { tap.handle(type, event) }
    }
    return Unmanaged.passUnretained(event) // ignored for listen-only taps; the event is untouched
}
