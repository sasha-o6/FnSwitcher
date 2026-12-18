/// Monotonic time in nanoseconds (the app uses CLOCK_UPTIME_RAW; tests use fake values).
public typealias Nanos = UInt64

/// User-tunable timing, clamped to safe ranges. Values are in seconds.
public struct Timing: Equatable {
    public static let tapMaxRange: ClosedRange<Double> = 0.150...0.600
    public static let multiTapRange: ClosedRange<Double> = 0.150...0.800

    public var tapMaxDuration: Double { didSet { tapMaxDuration = Self.clamp(tapMaxDuration, Self.tapMaxRange) } }
    public var multiTapWindow: Double { didSet { multiTapWindow = Self.clamp(multiTapWindow, Self.multiTapRange) } }

    public init(tapMaxDuration: Double = 0.300, multiTapWindow: Double = 0.350) {
        self.tapMaxDuration = Self.clamp(tapMaxDuration, Self.tapMaxRange)
        self.multiTapWindow = Self.clamp(multiTapWindow, Self.multiTapRange)
    }

    public static func nanos(_ seconds: Double) -> Nanos { Nanos(max(0, seconds) * 1_000_000_000) }

    private static func clamp(_ v: Double, _ r: ClosedRange<Double>) -> Double {
        v.isFinite ? min(max(v, r.lowerBound), r.upperBound) : r.lowerBound
    }
}
