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

enum WindowLocator {
    /// Private-but-long-stable call that maps an AX window to its CGWindowID.
    /// Looked up at run time because linking to it would stop Resizer from
    /// opening on a macOS version without it. nil then, and windows are
    /// matched by position and size instead.
    static let getWindowID: (@convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError)? = {
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2) // the C macro isn't imported
        guard let symbol = dlsym(rtldDefault, "_AXUIElementGetWindow") else { return nil }
        return unsafeBitCast(symbol, to: (@convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError).self)
    }()

    /// All normal, visible windows of other apps on the current Space, ordered
    /// front to back. Excludes Resizer's own windows, the desktop, the Dock,
    /// the menu bar and other system chrome.
    static func snapshot() -> [WindowTarget] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [] }
        let ownPID = ProcessInfo.processInfo.processIdentifier

        var result: [WindowTarget] = []
        for info in list {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let pidValue = info[kCGWindowOwnerPID as String] as? Int,
                  pid_t(pidValue) != ownPID,
                  let number = info[kCGWindowNumber as String] as? Int,
                  let alpha = info[kCGWindowAlpha as String] as? Double, alpha > 0,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  bounds.width >= 50, bounds.height >= 50
            else { continue }
            let name = info[kCGWindowOwnerName as String] as? String ?? ""
            result.append(WindowTarget(windowID: CGWindowID(number), pid: pid_t(pidValue), frame: bounds, appName: name))
        }
        return result
    }

    /// The frontmost window in `snapshot` whose frame contains `quartzPoint`.
    static func target(at quartzPoint: CGPoint, in snapshot: [WindowTarget]) -> WindowTarget? {
        snapshot.first { $0.frame.contains(quartzPoint) }
    }

    /// The Accessibility element for `target`. Fails if the app doesn't
    /// answer, or the window no longer exists or cannot be matched.
    static func axWindow(for target: WindowTarget) -> Result<AXUIElement, ResizeError> {
        let app = AXUIElementCreateApplication(target.pid)
        AXUIElementSetMessagingTimeout(app, AXAttr.timeout)

        var value: CFTypeRef?
        let answer = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
        if answer == .cannotComplete { return .failure(.notResponding) }
        guard answer == .success,
              let value, CFGetTypeID(value) == CFArrayGetTypeID(),
              let array = value as? [AnyObject]
        else { return .failure(.windowNotFound) }

        let windows: [AXUIElement] = array.compactMap { item in
            CFGetTypeID(item) == AXUIElementGetTypeID() ? (item as! AXUIElement) : nil
        }

        // The app's timeout does not carry over to its windows.
        for window in windows { AXUIElementSetMessagingTimeout(window, AXAttr.timeout) }

        // Preferred: exact match by window ID.
        if let getWindowID {
            for window in windows {
                var id: CGWindowID = 0
                if getWindowID(window, &id) == .success, id == target.windowID {
                    return .success(window)
                }
            }
        }

        // Fallback: match by geometry.
        for window in windows {
            guard let pos = AXAttr.point(window, kAXPositionAttribute),
                  let size = AXAttr.size(window, kAXSizeAttribute) else { continue }
            if abs(pos.x - target.frame.origin.x) <= 2, abs(pos.y - target.frame.origin.y) <= 2,
               abs(size.width - target.frame.width) <= 2, abs(size.height - target.frame.height) <= 2 {
                return .success(window)
            }
        }
        return .failure(.windowNotFound)
    }
}

/// Small helpers for reading and writing AX attributes.
enum AXAttr {
    /// Seconds to wait for an app to answer. A hung app must not freeze
    /// Resizer. Applies only to the element it is set on.
    static let timeout: Float = 1
    /// Seconds to wait for a size change, which can make an app lay out its
    /// whole window before it answers.
    static let resizeTimeout: Float = 3

    /// False for values no real window has, such as NaN or infinity. They come
    /// from other apps, and converting them to Int would crash.
    static func isPlausible(_ values: CGFloat...) -> Bool {
        values.allSatisfy { abs($0) <= 1_000_000 }
    }

    static func point(_ element: AXUIElement, _ name: String) -> CGPoint? {
        guard let value = copy(element, name), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        // The CF type was verified above, so the cast cannot fail.
        guard AXValueGetValue(value as! AXValue, .cgPoint, &point), isPlausible(point.x, point.y) else { return nil }
        return point
    }

    static func size(_ element: AXUIElement, _ name: String) -> CGSize? {
        guard let value = copy(element, name), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        guard AXValueGetValue(value as! AXValue, .cgSize, &size), isPlausible(size.width, size.height) else { return nil }
        return size
    }

    static func bool(_ element: AXUIElement, _ name: String) -> Bool? {
        guard let value = copy(element, name), CFGetTypeID(value) == CFBooleanGetTypeID() else { return nil }
        return CFBooleanGetValue((value as! CFBoolean))
    }

    @discardableResult
    static func set(_ element: AXUIElement, _ name: String, point: CGPoint) -> AXError {
        var p = point
        guard let value = AXValueCreate(.cgPoint, &p) else { return .failure }
        return AXUIElementSetAttributeValue(element, name as CFString, value)
    }

    @discardableResult
    static func set(_ element: AXUIElement, _ name: String, size: CGSize) -> AXError {
        var s = size
        guard let value = AXValueCreate(.cgSize, &s) else { return .failure }
        return AXUIElementSetAttributeValue(element, name as CFString, value)
    }

    @discardableResult
    static func set(_ element: AXUIElement, _ name: String, bool: Bool) -> AXError {
        AXUIElementSetAttributeValue(element, name as CFString, bool ? kCFBooleanTrue : kCFBooleanFalse)
    }

    private static func copy(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }
}
