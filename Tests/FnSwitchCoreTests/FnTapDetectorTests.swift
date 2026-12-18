import Testing
@testable import FnSwitchCore

private let ms: Nanos = 1_000_000

/// Feeds (input, time in ms) pairs and returns which ones completed a tap.
private func run(_ events: [(TapInput, Nanos)], tapMax: Double = 0.300) -> [Bool] {
    var d = FnTapDetector(tapMaxDuration: tapMax)
    return events.map { d.handle($0.0, at: $0.1 * ms) }
}

@Suite struct FnTapDetectorTests {
    @Test func quickTapIsRecognized() {
        #expect(run([(.fnDown, 1000), (.fnUp, 1080)]) == [false, true])
    }

    @Test func holdIsNotATap() {
        #expect(run([(.fnDown, 1000), (.fnUp, 1300)]) == [false, false]) // exactly tapMax: not a tap
        #expect(run([(.fnDown, 1000), (.fnUp, 2000)]) == [false, false])
    }

    @Test func configurableTapMax() {
        #expect(run([(.fnDown, 0), (.fnUp, 200)], tapMax: 0.150) == [false, false])
        #expect(run([(.fnDown, 0), (.fnUp, 500)], tapMax: 0.600) == [false, true])
    }

    // Fn+key, Fn+click, Fn+media key, Fn+scroll, Fn+other modifier all arrive as `.other`.
    @Test func fnPlusAnythingIsNotATap() {
        #expect(run([(.fnDown, 0), (.other, 20), (.fnUp, 60)]) == [false, false, false])
        #expect(run([(.fnDown, 0), (.other, 20), (.other, 30), (.fnUp, 60)]) == [false, false, false, false])
    }

    @Test func recoversAfterSpoiledPress() {
        #expect(run([(.fnDown, 0), (.other, 20), (.fnUp, 60), (.fnDown, 100), (.fnUp, 150)])
                == [false, false, false, false, true])
    }

    @Test func eventsOutsideAPressAreIgnored() {
        #expect(run([(.other, 0), (.fnUp, 5), (.fnDown, 10), (.fnUp, 50)]) == [false, false, false, true])
    }

    @Test func duplicateFnDownKeepsOriginalStart() {
        #expect(run([(.fnDown, 0), (.fnDown, 200), (.fnUp, 350)]) == [false, false, false])
    }

    @Test func resetDropsInProgressPress() {
        var d = FnTapDetector(tapMaxDuration: 0.3)
        _ = d.handle(.fnDown, at: 0)
        d.reset()
        do { let r = d.handle(.fnUp, at: 50 * ms); #expect(r == false) }
    }

    @Test func clockGoingBackwardsIsNotATap() {
        #expect(run([(.fnDown, 500), (.fnUp, 400)]) == [false, false])
    }
}

@Suite struct TimingTests {
    @Test func clampsToRanges() {
        var t = Timing(tapMaxDuration: 5, multiTapWindow: 0.01)
        #expect(t.tapMaxDuration == 0.600)
        #expect(t.multiTapWindow == 0.150)
        t.tapMaxDuration = .nan
        #expect(t.tapMaxDuration == 0.150)
        #expect(Timing().tapMaxDuration == 0.300 && Timing().multiTapWindow == 0.350)
    }
}
