import Testing
@testable import FnSwitchCore

private let ms: Nanos = 1_000_000
private let all = ["A", "B", "C", "D"]

/// `n` taps 100 ms apart starting at t = 1 s; returns the selections made.
private func taps(_ s: inout SwitchSequencer, _ n: Int, from start: Nanos = 1000) -> [String?] {
    (0..<n).map { s.tap(at: (start + Nanos($0) * 100) * ms) }
}

@Suite struct SwitchSequencerTests {
    @Test(arguments: [2, 3, 4], [1, 2, 3, 5])
    func tapSequenceSelectsSnapshotModCount(sources: Int, count: Int) {
        let ids = Array(all.prefix(sources))
        var s = SwitchSequencer(mru: ids, multiTapWindow: 0.350)
        let picked = taps(&s, count)
        #expect(picked == (1...count).map { ids[$0 % sources] }) // wraps around
        // Window expiry commits the final pick to the front; the rest keep their order.
        do { let r = s.expire(at: (1000 + Nanos(count - 1) * 100 + 350) * ms); #expect(r) }
        let final = ids[count % sources]
        #expect(s.mru == [final] + ids.filter { $0 != final })
    }

    @Test func firstTapSelectsPreviousImmediately() {
        var s = SwitchSequencer(mru: ["A", "B", "C"], multiTapWindow: 0.350)
        let r = s.tap(at: 0) // no waiting for the window
        #expect(r == "B")
        #expect(s.isInSequence)
    }

    @Test func singleSourceDoesNothing() {
        var s = SwitchSequencer(mru: ["A"], multiTapWindow: 0.350)
        do { let r = s.tap(at: 0); #expect(r == nil) }
        #expect(!s.isInSequence)
        var empty = SwitchSequencer(mru: [], multiTapWindow: 0.350)
        #expect(empty.tap(at: 0) == nil)
    }

    @Test func twoSourcesToggleOnSeparateTaps() {
        var s = SwitchSequencer(mru: ["A", "B"], multiTapWindow: 0.350)
        for (i, expected) in ["B", "A", "B", "A"].enumerated() {
            let t = Nanos(i) * 1000 * ms
            do { let r = s.tap(at: t); #expect(r == expected) }
            do { let r = s.expire(at: t + 350 * ms); #expect(r) }
            #expect(s.mru.first == expected)
        }
    }

    @Test func expiryDoesNotCommitEarly() {
        var s = SwitchSequencer(mru: ["A", "B", "C"], multiTapWindow: 0.350)
        _ = s.tap(at: 1000 * ms)
        do { let r = s.expire(at: 1349 * ms); #expect(!r) }
        #expect(s.mru == ["A", "B", "C"] && s.isInSequence)
        do { let r = s.expire(at: 1350 * ms); #expect(r) }
        #expect(s.mru == ["B", "A", "C"] && !s.isInSequence)
        let again = s.expire(at: 5000 * ms) // nothing left to commit
        #expect(!again)
    }

    @Test func lateTapAfterWindowStartsNewSequenceFromCommittedMRU() {
        var s = SwitchSequencer(mru: ["A", "B", "C"], multiTapWindow: 0.350)
        do { let r = s.tap(at: 1000 * ms); #expect(r == "B") }
        do { let r = s.tap(at: 1100 * ms); #expect(r == "C") }
        // Timer has not fired yet, but this tap is outside the window: commit [C, A, B] first.
        do { let r = s.tap(at: 1600 * ms); #expect(r == "A") }
        do { let r = s.expire(at: 2000 * ms); #expect(r) }
        #expect(s.mru == ["A", "C", "B"])
    }

    @Test func externalChangeMovesSourceToFront() {
        var s = SwitchSequencer(mru: ["A", "B", "C"], multiTapWindow: 0.350)
        s.selectionChanged(to: "C")
        #expect(s.mru == ["C", "A", "B"])
        s.selectionChanged(to: "C")
        #expect(s.mru == ["C", "A", "B"])
        s.selectionChanged(to: "Unknown") // not an enabled keyboard source: ignored
        #expect(s.mru == ["C", "A", "B"])
    }

    @Test func ownSelectionEchoesDuringSequenceAreIgnored() {
        var s = SwitchSequencer(mru: ["A", "B", "C", "D"], multiTapWindow: 0.350)
        do { let r = s.tap(at: 1000 * ms); #expect(r == "B") }
        s.selectionChanged(to: "B")
        do { let r = s.tap(at: 1100 * ms); #expect(r == "C") }
        s.selectionChanged(to: "B") // late echo of the first selection
        s.selectionChanged(to: "C")
        #expect(s.isInSequence)
        do { let r = s.tap(at: 1200 * ms); #expect(r == "D") }
        do { let r = s.expire(at: 1550 * ms); #expect(r) }
        #expect(s.mru == ["D", "A", "B", "C"])
        s.selectionChanged(to: "D") // echo after commit: no change
        #expect(s.mru == ["D", "A", "B", "C"])
    }

    @Test func externalChangeDuringSequenceAbortsIt() {
        var s = SwitchSequencer(mru: ["A", "B", "C", "D"], multiTapWindow: 0.350)
        do { let r = s.tap(at: 1000 * ms); #expect(r == "B") }
        s.selectionChanged(to: "D") // user picked D from the menu bar
        #expect(!s.isInSequence)
        #expect(s.mru == ["D", "A", "B", "C"])
        do { let r = s.expire(at: 2000 * ms); #expect(!r) }
        do { let r = s.tap(at: 3000 * ms); #expect(r == "A") }
    }

    @Test func sourceRemovedAndAdded() {
        var s = SwitchSequencer(mru: ["A", "B", "C"], multiTapWindow: 0.350)
        s.sourcesChanged(["C", "A", "E"]) // B removed, E added at the end
        #expect(s.mru == ["A", "C", "E"])
        do { let r = s.tap(at: 0); #expect(r == "C") }
    }

    @Test func sourcesChangedDuringSequenceCommitsFirst() {
        var s = SwitchSequencer(mru: ["A", "B", "C"], multiTapWindow: 0.350)
        do { let r = s.tap(at: 0); #expect(r == "B") }
        do { let r = s.tap(at: 100 * ms); #expect(r == "C") }
        s.sourcesChanged(["A", "B"]) // C (the current pick) was removed
        #expect(!s.isInSequence)
        #expect(s.mru == ["A", "B"])
        s.selectionChanged(to: "B") // the system falls back to some source; we follow it
        #expect(s.mru == ["B", "A"])
    }

    @Test func persistedOrderSurvivesRefresh() {
        var s = SwitchSequencer(mru: ["C", "A"], multiTapWindow: 0.350) // restored from defaults
        s.sourcesChanged(["A", "B", "C"])
        #expect(s.mru == ["C", "A", "B"])
    }
}
