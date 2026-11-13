import AppKit
import ApplicationServices

// STUB — owned by the "accessibility engine" task. Keep these signatures.
enum AccessibilityPermission {
    /// True when the user has enabled Resizer under
    /// System Settings → Privacy & Security → Accessibility.
    static var isGranted: Bool {
        false
    }

    /// Asks macOS to show its own "would like to control this computer" prompt,
    /// which also adds Resizer to the Accessibility list. Does not block.
    static func requestPrompt() {
    }

    /// Opens System Settings at Privacy & Security → Accessibility.
    static func openSystemSettings() {
    }
}
