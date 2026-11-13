import AppKit
import ApplicationServices

/// What a successful resize actually produced. Apps may enforce minimum or
/// maximum window sizes, so `actual` can differ from `requested`.
struct ResizeResult: Equatable {
    let requested: CGSize
    let actual: CGSize

    var isExact: Bool {
        abs(requested.width - actual.width) < 1 && abs(requested.height - actual.height) < 1
    }
}

enum ResizeError: Error, Equatable {
    /// Accessibility permission is missing.
    case notTrusted
    /// The window disappeared or could not be matched to an AX element.
    case windowNotFound
    /// The window is in native full screen.
    case fullScreen
    /// The app does not allow this window's size to be changed.
    case notResizable
    /// The Accessibility API refused the change.
    case apiFailure(Int32)

    /// Short, user-facing explanation suitable for a HUD.
    var message: String {
        switch self {
        case .notTrusted: return "Resizer needs Accessibility access"
        case .windowNotFound: return "Couldn't find that window"
        case .fullScreen: return "Full-screen windows can't be resized"
        case .notResizable: return "This window can't be resized"
        case .apiFailure: return "The app refused the resize"
        }
    }
}

// STUB — owned by the "accessibility engine" task. Keep these signatures.
enum WindowResizer {
    /// Resizes `target` to `size` (points), keeping its top-left corner in
    /// place unless that would push the window off its screen, then raises it.
    static func resize(_ target: WindowTarget, to size: CGSize) -> Result<ResizeResult, ResizeError> {
        .failure(.windowNotFound)
    }

    /// Pure helper: where the window's top-left should be so that a window of
    /// `newSize` stays inside `visibleFrame`. All values in Quartz coordinates.
    static func adjustedOrigin(current: CGPoint, newSize: CGSize, visibleFrame: CGRect) -> CGPoint {
        current
    }
}
