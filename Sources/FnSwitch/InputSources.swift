import Carbon
import Foundation

/// Thin adapter over Text Input Sources: enabled, select-capable keyboard sources only.
@MainActor
final class InputSourceStore {
    private(set) var ids: [String] = []
    private var byID: [String: TISInputSource] = [:]

    func reload() {
        let filter = [
            kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
            kTISPropertyInputSourceIsSelectCapable as String: true,
        ] as CFDictionary
        let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] ?? []
        ids = []
        byID = [:]
        for source in list {
            guard let id = Self.string(source, kTISPropertyInputSourceID), byID[id] == nil else { continue }
            ids.append(id)
            byID[id] = source
        }
    }

    func currentID() -> String? {
        TISCopyCurrentKeyboardInputSource().flatMap { Self.string($0.takeRetainedValue(), kTISPropertyInputSourceID) }
    }

    func currentName() -> String? {
        TISCopyCurrentKeyboardInputSource().flatMap { Self.string($0.takeRetainedValue(), kTISPropertyLocalizedName) }
    }

    func select(_ id: String) {
        guard let source = byID[id] else { return }
        let status = TISSelectInputSource(source)
        if status != noErr { log.error("TISSelectInputSource failed, OSStatus \(status, privacy: .public)") }
    }

    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let value = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(value).takeUnretainedValue() as String
    }
}
