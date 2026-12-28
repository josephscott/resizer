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
    /// The app is frozen, or too busy to answer in time.
    case notResponding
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
        case .notResponding: return "The app isn't responding"
        case .windowNotFound: return "Couldn't find that window"
        case .fullScreen: return "Full-screen windows can't be resized"
        case .notResizable: return "This window can't be resized"
        case .apiFailure: return "The app refused the resize"
        }
    }
}

enum WindowResizer {
    /// Resizes `target` to `size` (points), keeping its top-left corner in
    /// place unless that would push the window off its screen. With
    /// `bringToFront`, it then raises the window and activates its app; pick
    /// mode passes false while it stays open, since activating another app
    /// would end it.
    static func resize(_ target: WindowTarget, to size: CGSize,
                       bringToFront shouldBringToFront: Bool = true) -> Result<ResizeResult, ResizeError> {
        guard AccessibilityPermission.isGranted else { return .failure(.notTrusted) }
        let window: AXUIElement
        switch WindowLocator.axWindow(for: target) {
        case .success(let found): window = found
        case .failure(let error): return .failure(error)
        }

        if AXAttr.bool(window, "AXFullScreen") == true { return .failure(.fullScreen) }

        var settable: DarwinBoolean = false
        let answer = AXUIElementIsAttributeSettable(window, kAXSizeAttribute as CFString, &settable)
        if answer == .cannotComplete { return .failure(.notResponding) }
        guard answer == .success, settable.boolValue else { return .failure(.notResizable) }

        // Chrome/Electron apps animate or ignore AX resizes while enhanced
        // user interface is on, so switch it off for the duration.
        let app = AXUIElementCreateApplication(target.pid)
        AXUIElementSetMessagingTimeout(app, AXAttr.timeout)
        let enhancedKey = "AXEnhancedUserInterface"
        let wasEnhanced = AXAttr.bool(app, enhancedKey) == true
        if wasEnhanced { AXAttr.set(app, enhancedKey, bool: false) }
        defer { if wasEnhanced { AXAttr.set(app, enhancedKey, bool: true) } }

        let currentOrigin = AXAttr.point(window, kAXPositionAttribute) ?? target.frame.origin
        let currentSize = AXAttr.size(window, kAXSizeAttribute) ?? target.frame.size
        let currentFrame = CGRect(origin: currentOrigin, size: currentSize)

        let visible = Geometry.visibleFrameQuartz(containing: currentFrame)
        func origin(for newSize: CGSize) -> CGPoint {
            guard let visible else { return currentOrigin }
            return adjustedOrigin(current: currentOrigin, newSize: newSize, visibleFrame: visible)
        }
        let newOrigin = origin(for: size)

        AXUIElementSetMessagingTimeout(window, AXAttr.resizeTimeout)
        let firstSet = AXAttr.set(window, kAXSizeAttribute, size: size)
        if firstSet == .cannotComplete { return .failure(.notResponding) }
        if firstSet != .success { return .failure(.apiFailure(firstSet.rawValue)) }

        if differs(newOrigin, currentOrigin) {
            AXAttr.set(window, kAXPositionAttribute, point: newOrigin) // some windows can't move; ignore
        }

        // macOS may clamp the first size change against the screen edge when
        // the window didn't fit at its old position; setting again after the
        // move gets the true size.
        AXAttr.set(window, kAXSizeAttribute, size: size)

        guard let actual = AXAttr.size(window, kAXSizeAttribute) else {
            return .failure(.notResponding)
        }

        // The app may have settled on another size than the one the window was
        // moved for, so place it for the size it really has.
        let finalOrigin = origin(for: actual)
        if differs(finalOrigin, newOrigin) {
            AXAttr.set(window, kAXPositionAttribute, point: finalOrigin)
        }

        if shouldBringToFront { bringToFront(window, pid: target.pid) }

        return .success(ResizeResult(requested: size, actual: actual))
    }

    private static func differs(_ a: CGPoint, _ b: CGPoint) -> Bool {
        abs(a.x - b.x) > 0.5 || abs(a.y - b.y) > 0.5
    }

    /// Raises `target` and activates its app. Returns false, doing nothing,
    /// if the window is gone.
    @discardableResult
    static func bringToFront(_ target: WindowTarget) -> Bool {
        guard case .success(let window) = WindowLocator.axWindow(for: target) else { return false }
        bringToFront(window, pid: target.pid)
        return true
    }

    private static func bringToFront(_ window: AXUIElement, pid: pid_t) {
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        AXAttr.set(window, kAXMainAttribute, bool: true)
        NSRunningApplication(processIdentifier: pid)?.activate()
    }

    /// Pure helper: where the window's top-left should be so that a window of
    /// `newSize` stays inside `visibleFrame`. All values in Quartz coordinates.
    static func adjustedOrigin(current: CGPoint, newSize: CGSize, visibleFrame: CGRect) -> CGPoint {
        var origin = current
        if current.x + newSize.width > visibleFrame.maxX {
            origin.x = max(visibleFrame.minX, visibleFrame.maxX - newSize.width)
        }
        if current.y + newSize.height > visibleFrame.maxY {
            origin.y = max(visibleFrame.minY, visibleFrame.maxY - newSize.height)
        }
        return origin
    }
}
