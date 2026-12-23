import Foundation

/// The user's list of sizes, persisted in UserDefaults as JSON.
/// Main-thread only.
final class SizeStore {
    static let shared = SizeStore()

    /// Posted (object: the store) after `sizes` changes.
    static let didChangeNotification = Notification.Name("SizeStoreDidChange")

    static let defaultSizes = [WindowSize(width: 1280, height: 720)]

    private static let defaultsKey = "sizes"
    private let defaults: UserDefaults

    private(set) var sizes: [WindowSize]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.defaultsKey),
           let decoded = Self.decode(data) {
            sizes = decoded
        } else {
            sizes = Self.defaultSizes
        }
    }

    /// Decodes a saved list, skipping entries that can't be read so that one
    /// damaged entry doesn't lose the rest. Returns nil when nothing could be
    /// read; a list saved as empty stays empty.
    private static func decode(_ data: Data) -> [WindowSize]? {
        struct Entry: Decodable {
            let size: WindowSize?
            init(from decoder: Decoder) { size = try? WindowSize(from: decoder) }
        }
        guard let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return nil }

        var seen = Set<UUID>()
        let sizes = entries.compactMap { entry -> WindowSize? in
            guard var size = entry.size else { return nil }
            size.width = WindowSize.clamp(size.width)
            size.height = WindowSize.clamp(size.height)
            // The menu finds sizes by id, so two must never share one.
            if !seen.insert(size.id).inserted { size.id = UUID() }
            return size
        }
        return sizes.isEmpty && !entries.isEmpty ? nil : sizes
    }

    /// Replaces the whole list, saves it and notifies observers. An empty
    /// list is allowed.
    func replaceAll(_ newSizes: [WindowSize]) {
        guard newSizes != sizes else { return }
        sizes = newSizes
        if let data = try? JSONEncoder().encode(newSizes) {
            defaults.set(data, forKey: Self.defaultsKey)
        }
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }
}
