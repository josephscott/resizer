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
           let decoded = try? JSONDecoder().decode([WindowSize].self, from: data) {
            sizes = decoded
        } else {
            sizes = Self.defaultSizes
        }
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
