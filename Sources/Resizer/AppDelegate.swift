import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = SizeStore.shared
    private let pickController = PickController()
    private var statusMenu: StatusMenuController?
    private var sizeEditor: SizeEditorWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        statusMenu = StatusMenuController(
            store: store,
            onPick: { [weak self] size in self?.startPick(size) },
            onEditSizes: { [weak self] in self?.showSizeEditor() }
        )
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func startPick(_ size: WindowSize) {
        guard AccessibilityPermission.isGranted else {
            presentPermissionAlert()
            return
        }
        pickController.begin(size: size)
    }

    private func showSizeEditor() {
        pickController.cancel()
        if sizeEditor == nil {
            sizeEditor = SizeEditorWindowController(store: store)
        }
        sizeEditor?.show()
    }

    private func presentPermissionAlert() {
        // Registers Resizer in the Accessibility list so the user only has to
        // flip the switch.
        AccessibilityPermission.requestPrompt()

        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "Resizer needs Accessibility access"
        alert.informativeText = """
            macOS only lets apps resize other apps' windows after you allow it. \
            Turn on Resizer in System Settings → Privacy & Security → Accessibility, \
            then pick a size again.
            """
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            AccessibilityPermission.openSystemSettings()
        }
    }
}
