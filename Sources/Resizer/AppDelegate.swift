import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = SizeStore.shared
    private let pickController = PickController()
    private var statusMenu: StatusMenuController?
    private var sizeEditor: SizeEditorWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusMenu = StatusMenuController(
            store: store,
            onPick: { [weak self] size in self?.startPick(size) },
            onEditSizes: { [weak self] in self?.showSizeEditor() },
            onAbout: { [weak self] in self?.showAbout() }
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
        installMainMenu()
        if sizeEditor == nil {
            sizeEditor = SizeEditorWindowController(store: store)
        }
        sizeEditor?.show()
    }

    private func showAbout() {
        pickController.cancel()
        installMainMenu()
        AboutPanel.show()
    }

    /// Only Resizer's own windows need the hidden main menu (for ⌘C/⌘V/⌘W),
    /// and building it at launch costs about 0.7 MB that most sessions never
    /// use, so it is installed the first time one of them opens.
    private func installMainMenu() {
        if NSApp.mainMenu == nil {
            NSApp.mainMenu = MainMenu.make()
        }
    }

    private func presentPermissionAlert() {
        // The first time, macOS shows its own prompt, which also adds Resizer
        // to the Accessibility list. It only ever appears once, so later
        // attempts get our alert instead of the two stacking up.
        let promptedKey = "didShowSystemAccessibilityPrompt"
        if !UserDefaults.standard.bool(forKey: promptedKey) {
            UserDefaults.standard.set(true, forKey: promptedKey)
            AccessibilityPermission.requestPrompt()
            return
        }

        // An entry can look turned on but not work, because it belongs to a
        // copy signed with another certificate. Only removing it helps.
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "Resizer needs Accessibility access"
        alert.informativeText = """
            macOS only lets apps resize other apps' windows after you allow it. \
            Turn on Resizer in System Settings → Privacy & Security → Accessibility, \
            then pick a size again.

            If it already looks turned on, remove it with the − button, \
            then pick a size again.
            """
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            // Re-registers Resizer if its entry was removed from the list
            // (macOS then shows its own prompt again); otherwise a no-op.
            AccessibilityPermission.requestPrompt()
            AccessibilityPermission.openSystemSettings()
        }
    }
}
