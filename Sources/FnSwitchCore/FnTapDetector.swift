/// What the event tap reports. Deliberately carries no key codes or characters.
public enum TapInput: Equatable {
    case fnDown
    case fnUp
    /// Any other observed event: key down, mouse button, scroll, media key, other modifier.
    case other
}

/// Recognizes a clean Fn tap: Fn down → Fn up, shorter than `tapMax`, with nothing else in between.
/// Value type with no allocation so it can run inside the event tap callback.
public struct FnTapDetector {
    private enum State: Equatable {
        case idle
        case armed(since: Nanos)
        case spoiled
    }

    private var state: State = .idle
    public var tapMax: Nanos

    public init(tapMaxDuration: Double) {
        tapMax = Timing.nanos(tapMaxDuration)
    }

    /// Returns `true` exactly when `input` completes a tap.
    public mutating func handle(_ input: TapInput, at t: Nanos) -> Bool {
        switch (state, input) {
        case (.idle, .fnDown):
            state = .armed(since: t)
        case (.armed, .other):
            state = .spoiled
        case let (.armed(t0), .fnUp):
            state = .idle
            return t >= t0 && t - t0 < tapMax
        case (.spoiled, .fnUp):
            state = .idle
        default:
            break // idle + other/fnUp, armed + fnDown, spoiled + other/fnDown
        }
        return false
    }

    /// Forget any in-progress press (tap re-enabled, wake from sleep, toggled off).
    public mutating func reset() { state = .idle }
}
