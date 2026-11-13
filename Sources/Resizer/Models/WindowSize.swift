import Foundation

/// One entry in the user's list of window sizes. Dimensions are in points,
/// the unit macOS uses for window frames (on a Retina display 1 point is
/// 2 pixels).
struct WindowSize: Codable, Equatable, Identifiable {
    /// Smallest and largest value accepted for a width or height.
    static let dimensionRange = 100...16384

    var id: UUID
    /// Optional label such as "720p". Empty means no label.
    var name: String
    var width: Int
    var height: Int

    init(id: UUID = UUID(), name: String = "", width: Int, height: Int) {
        self.id = id
        self.name = name
        self.width = width
        self.height = height
    }

    var cgSize: CGSize {
        CGSize(width: width, height: height)
    }

    /// "1280 × 720"
    var dimensionsText: String {
        "\(width) × \(height)"
    }

    /// "720p — 1280 × 720", or just "1280 × 720" when there is no name.
    var menuTitle: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? dimensionsText : "\(trimmed) — \(dimensionsText)"
    }

    static func clamp(_ value: Int) -> Int {
        min(max(value, dimensionRange.lowerBound), dimensionRange.upperBound)
    }
}
