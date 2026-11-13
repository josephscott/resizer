import AppKit

// STUB — owned by the "pick mode" task. Keep these signatures.
/// A small transient, non-interactive message bubble (like the macOS volume
/// HUD) used to report problems, e.g. "This window can't be resized".
enum HUD {
    /// Shows `message` centered near the bottom of `screen` (main screen when
    /// nil) for about 1.8 seconds, then fades out. `symbolName` is an optional
    /// SF Symbol drawn before the text. A new call replaces any visible HUD.
    static func show(_ message: String, symbolName: String? = nil, on screen: NSScreen? = nil) {
    }
}
