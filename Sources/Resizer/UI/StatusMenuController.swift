import AppKit

/// Owns the menu bar icon and its menu.
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let store: SizeStore
    private let onPick: (WindowSize) -> Void
    private let onEditSizes: () -> Void
    private let onAbout: () -> Void
    private let statusItem: NSStatusItem

    init(store: SizeStore,
         onPick: @escaping (WindowSize) -> Void,
         onEditSizes: @escaping () -> Void,
         onAbout: @escaping () -> Void) {
        self.store = store
        self.onPick = onPick
        self.onEditSizes = onEditSizes
        self.onAbout = onAbout
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            if let image = Self.statusImage() {
                image.isTemplate = true
                button.image = image
            } else {
                button.title = "⤢"
            }
        }

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu
    }

    private static func statusImage() -> NSImage? {
        let names = [
            "arrow.up.left.and.arrow.down.right",
            "arrow.up.backward.and.arrow.down.forward",
            "macwindow",
        ]
        for name in names {
            if let image = NSImage(systemSymbolName: name, accessibilityDescription: "Resizer") {
                return image
            }
        }
        return nil
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(NSMenuItem.sectionHeader(title: "Resize Window To"))

        let sizes = store.sizes
        if sizes.isEmpty {
            let empty = NSMenuItem(title: "No Sizes", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }
        for (index, size) in sizes.enumerated() {
            let key = index < 9 ? String(index + 1) : ""
            let item = NSMenuItem(title: size.menuTitle, action: #selector(pickSize(_:)), keyEquivalent: key)
            item.keyEquivalentModifierMask = []
            item.target = self
            item.representedObject = size.id
            menu.addItem(item)
        }

        menu.addItem(.separator())
        let edit = NSMenuItem(title: "Edit Sizes…", action: #selector(editSizes(_:)), keyEquivalent: ",")
        edit.target = self
        menu.addItem(edit)
        let login = NSMenuItem(title: "Open at Login", action: #selector(toggleOpenAtLogin(_:)), keyEquivalent: "")
        login.target = self
        login.state = LoginItem.isEnabled ? .on : .off
        menu.addItem(login)

        if !AccessibilityPermission.isGranted {
            menu.addItem(.separator())
            let grant = NSMenuItem(title: "Grant Accessibility Access…", action: #selector(grantAccess(_:)), keyEquivalent: "")
            grant.target = self
            grant.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
            menu.addItem(grant)
        }

        menu.addItem(.separator())
        let about = NSMenuItem(title: "About Resizer", action: #selector(showAbout(_:)), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        let quit = NSMenuItem(title: "Quit Resizer", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    // MARK: - Actions

    @objc private func pickSize(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let size = store.sizes.first(where: { $0.id == id }) else { return }
        onPick(size)
    }

    @objc private func editSizes(_ sender: NSMenuItem) {
        onEditSizes()
    }

    @objc private func toggleOpenAtLogin(_ sender: NSMenuItem) {
        LoginItem.toggle()
    }

    @objc private func showAbout(_ sender: NSMenuItem) {
        onAbout()
    }

    @objc private func grantAccess(_ sender: NSMenuItem) {
        AccessibilityPermission.requestPrompt()
        AccessibilityPermission.openSystemSettings()
    }
}
