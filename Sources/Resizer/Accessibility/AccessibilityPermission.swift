import AppKit
import ApplicationServices

enum AccessibilityPermission {
    /// True when the user has enabled Resizer under
    /// System Settings → Privacy & Security → Accessibility.
    static var isGranted: Bool {
        AXIsProcessTrusted()
    }

    /// Asks macOS to show its own "would like to control this computer" prompt,
    /// which also adds Resizer to the Accessibility list. Does not block.
    static func requestPrompt() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    /// Opens System Settings at Privacy & Security → Accessibility.
    static func openSystemSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }
}
