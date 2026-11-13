import AppKit

// Diagnostic: report whether this build has Accessibility access, then quit.
// Must be launched through Launch Services so macOS attributes the check to
// Resizer rather than to the terminal:
//   open -n -W --stdout /tmp/status.txt build/Resizer.app --args --accessibility-status
if CommandLine.arguments.contains("--accessibility-status") {
    print(AccessibilityPermission.isGranted ? "granted" : "not granted")
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
// Menu bar only: no Dock icon, no app switcher entry. Info.plist sets
// LSUIElement too; this covers running the bare executable via `swift run`.
app.setActivationPolicy(.accessory)
app.run()
