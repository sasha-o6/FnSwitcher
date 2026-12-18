/// Most-recently-used input sources plus Cmd+Tab-like multi-tap sequences.
/// Sources are identified only by their input source ID strings.
public struct SwitchSequencer {
    /// MRU order; index 0 is the current source (outside a sequence).
    public private(set) var mru: [String]
    public var window: Nanos

    private var snapshot: [String] = []   // MRU captured at the first tap; empty = no sequence
    private var step = 0                  // number of taps in the current sequence
    private var lastTap: Nanos = 0
    private var ownSelections: Set<String> = []

    public init(mru: [String] = [], multiTapWindow: Double) {
        self.mru = mru
        window = Timing.nanos(multiTapWindow)
    }

    public var isInSequence: Bool { !snapshot.isEmpty }

    private var sequenceTarget: String { snapshot[step % snapshot.count] }

    /// A tap was recognized at `t`. Returns the source to select right now, or nil.
    public mutating func tap(at t: Nanos) -> String? {
        if isInSequence, t > lastTap, t - lastTap > window { commit() } // expiry timer ran late
        if !isInSequence {
            guard mru.count >= 2 else { return nil }
            snapshot = mru
            step = 0
        }
        step += 1
        lastTap = t
        let id = sequenceTarget
        ownSelections.insert(id)
        return id
    }

    /// Call when the multi-tap window may have elapsed. Returns true if the sequence was committed.
    @discardableResult
    public mutating func expire(at t: Nanos) -> Bool {
        guard isInSequence, t >= lastTap, t - lastTap >= window else { return false }
        commit()
        return true
    }

    /// The system reports `currentID` as the selected source (any cause).
    public mutating func selectionChanged(to currentID: String) {
        if isInSequence {
            if ownSelections.contains(currentID) { return } // echo of our own selection
            snapshot = []                                  // changed by other means: abort
            ownSelections = []
        }
        moveToFront(currentID)
    }

    /// The set of enabled sources changed. Removed ones are dropped, new ones appended.
    public mutating func sourcesChanged(_ ids: [String]) {
        commit()
        var next = mru.filter { ids.contains($0) }
        for id in ids where !next.contains(id) { next.append(id) }
        mru = next
    }

    private mutating func commit() {
        guard isInSequence else { return }
        moveToFront(sequenceTarget)
        snapshot = []
        step = 0
        ownSelections = []
    }

    private mutating func moveToFront(_ id: String) {
        guard let i = mru.firstIndex(of: id), i > 0 else { return }
        mru.insert(mru.remove(at: i), at: 0)
    }
}
