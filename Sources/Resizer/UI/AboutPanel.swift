import AppKit

/// The standard macOS About panel. It reads the app name, icon and version
/// ("Version 1.0 (1)") from Info.plist; the text below the version comes
/// from `credits`, which is the place to add more details later.
enum AboutPanel {
    private static let repository = "github.com/josephscott/resizer"

    static func show() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits()])
    }

    private static func credits() -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.paragraphSpacing = 6
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraph,
        ]
        let text = NSMutableAttributedString(
            string: "Resize any window to a saved size from the menu bar.\n",
            attributes: attributes
        )
        // The panel opens links in the default browser.
        text.append(NSAttributedString(
            string: repository,
            attributes: attributes.merging([.link: "https://\(repository)"]) { $1 }
        ))
        return text
    }
}
