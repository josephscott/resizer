import AppKit
import ApplicationServices

/// A window belonging to another app, as seen at one moment in time.
struct WindowTarget: Equatable {
    let windowID: CGWindowID
    let pid: pid_t
    /// Window frame in Quartz coordinates (see `Geometry`).
    let frame: CGRect
    /// Owning app's name, e.g. "Safari". May be empty.
    let appName: String
}

// STUB — owned by the "accessibility engine" task. Keep these signatures.
enum WindowLocator {
    /// All normal, visible windows of other apps on the current Space, ordered
    /// front to back. Excludes Resizer's own windows, the desktop, the Dock,
    /// the menu bar and other system chrome.
    static func snapshot() -> [WindowTarget] {
        []
    }

    /// The frontmost window in `snapshot` whose frame contains `quartzPoint`.
    static func target(at quartzPoint: CGPoint, in snapshot: [WindowTarget]) -> WindowTarget? {
        nil
    }

    /// The Accessibility element for `target`, or nil if it no longer exists
    /// or cannot be matched.
    static func axWindow(for target: WindowTarget) -> AXUIElement? {
        nil
    }
}
