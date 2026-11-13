import AppKit

/// Coordinate conversion between the two systems macOS uses.
///
/// - **Quartz** (a.k.a. "global display" or "AX") coordinates: origin at the
///   TOP-left of the primary display, y grows DOWN. Used by the Accessibility
///   API (`kAXPositionAttribute`), `CGWindowListCopyWindowInfo` bounds and
///   `CGEvent` locations.
/// - **Cocoa** coordinates: origin at the BOTTOM-left of the primary display,
///   y grows UP. Used by `NSScreen.frame`, `NSWindow.frame` and
///   `NSEvent.mouseLocation`.
///
/// Throughout Resizer, any `CGRect`/`CGPoint` describing another app's window
/// is in Quartz coordinates unless a name says otherwise.
enum Geometry {
    /// Height of the primary display (the one whose Cocoa origin is 0,0).
    static var primaryScreenHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 0
    }

    static func cocoaRect(fromQuartz rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: primaryScreenHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    static func quartzRect(fromCocoa rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: primaryScreenHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    static func quartzPoint(fromCocoa point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: primaryScreenHeight - point.y)
    }

    /// The screen that shows the largest part of `quartzRect`, falling back to
    /// the main screen when the rect is entirely off-screen.
    static func screen(containing quartzRect: CGRect) -> NSScreen? {
        let cocoa = cocoaRect(fromQuartz: quartzRect)
        var best: NSScreen?
        var bestArea: CGFloat = 0
        for screen in NSScreen.screens {
            let overlap = screen.frame.intersection(cocoa)
            let area = overlap.isNull ? 0 : overlap.width * overlap.height
            if area > bestArea {
                bestArea = area
                best = screen
            }
        }
        return best ?? NSScreen.main ?? NSScreen.screens.first
    }

    /// The usable area (excluding menu bar and Dock) of the screen showing
    /// most of `quartzRect`, in Quartz coordinates.
    static func visibleFrameQuartz(containing windowFrame: CGRect) -> CGRect? {
        guard let screen = screen(containing: windowFrame) else { return nil }
        return quartzRect(fromCocoa: screen.visibleFrame)
    }
}
