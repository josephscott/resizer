import AppKit

// Checks Resizer's own code against real windows. Scripts/check-windows.sh
// compiles these files together with Sources/Resizer into an app of their own,
// so nothing here ships.
//
// It runs as two processes, because Resizer ignores windows of its own process:
// one shows test windows (TestWindows.swift), the other resizes them.

setvbuf(stdout, nil, _IOLBF, 0)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

if CommandLine.arguments.contains("--test-windows") {
    TestWindows().run()
} else if AccessibilityPermission.isGranted {
    app.finishLaunching()
    exit(WindowChecks().run() ? 0 : 1)
} else {
    print("no access")
    AccessibilityPermission.requestPrompt()
    exit(2)
}
