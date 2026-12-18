import AppKit
import FnSwitchCore

/// Two sliders: max tap duration and multi-tap window (in milliseconds, 10 ms steps).
@MainActor
final class SettingsWindow: NSWindowController {
    private var timing: Timing
    private let onChange: (Timing) -> Void
    private let tapLabel = NSTextField(labelWithString: "")
    private let windowLabel = NSTextField(labelWithString: "")

    init(timing: Timing, onChange: @escaping (Timing) -> Void) {
        self.timing = timing
        self.onChange = onChange
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 160),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "FnSwitch Settings"
        window.isReleasedWhenClosed = false
        super.init(window: window)

        let stack = NSStackView(views: [
            tapLabel, slider(Timing.tapMaxRange, timing.tapMaxDuration, #selector(tapChanged)),
            windowLabel, slider(Timing.multiTapRange, timing.multiTapWindow, #selector(windowChanged)),
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 20, bottom: 16, right: 20)
        window.contentView = stack
        updateLabels()
        window.center()
    }

    required init?(coder: NSCoder) { nil }

    private func slider(_ range: ClosedRange<Double>, _ value: Double, _ action: Selector) -> NSSlider {
        let slider = NSSlider(value: value * 1000, minValue: range.lowerBound * 1000,
                              maxValue: range.upperBound * 1000, target: self, action: action)
        slider.widthAnchor.constraint(equalToConstant: 320).isActive = true
        return slider
    }

    private func seconds(_ slider: NSSlider) -> Double { (slider.doubleValue / 10).rounded() / 100 }

    @objc private func tapChanged(_ sender: NSSlider) {
        timing.tapMaxDuration = seconds(sender)
        updateLabels()
        onChange(timing)
    }

    @objc private func windowChanged(_ sender: NSSlider) {
        timing.multiTapWindow = seconds(sender)
        updateLabels()
        onChange(timing)
    }

    private func updateLabels() {
        tapLabel.stringValue = "Max Fn tap duration: \(Int((timing.tapMaxDuration * 1000).rounded())) ms"
        windowLabel.stringValue = "Multi-tap window: \(Int((timing.multiTapWindow * 1000).rounded())) ms"
    }
}
