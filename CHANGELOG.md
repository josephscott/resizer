# Changelog

Changes people using Resizer will notice. Add each one under Unreleased as it lands. RELEASING.md covers turning Unreleased into a version.

## Unreleased

## 3.1.0 - 2026-12-28

- **Requires macOS 15 or later.** On macOS 14, stay on 3.0.0. The install command would replace it with a version that does not open.
- Picking a size right after a window leaves full screen works the first time. The crosshair could disappear at once.
- ⌘Z undoes changes in Edit Sizes, such as a removed size, and ⇧⌘Z redoes them, until you close the window.
- Clicking a window of a frozen app says the app isn't responding, not that the window couldn't be found.
- VoiceOver reads Resizer's messages, such as when a window can't be resized.

## 3.0.0 - 2026-12-23

- **Accessibility access has to be turned on again after this update.** Resizer is signed with a new certificate, so macOS sees it as a different app. In System Settings → Privacy & Security → Accessibility, remove Resizer with the − button, then pick a size to turn it back on.
- The message about Accessibility access explains what to do when Resizer already looks turned on.
- About Resizer links to the project on GitHub.
- A damaged entry in the saved sizes no longer resets the whole list.

## 2.0.0 - 2026-12-22

- Uses less memory, about 3 MB less when idle.
- Smaller download.
- Other programs can no longer load code into Resizer to use its Accessibility access.
- Fixed windows moving further than needed when an app limits their size.
- An app that stops responding holds Resizer up for less time.

## 1.1.0 - 2026-11-13

First public release.

- Pick a size from the menu bar, then click a window to resize it. With the menu open, 1–9 picks a size.
- Shift-click to resize several windows in a row. Esc finishes.
- Edit Sizes window to add, remove, name and reorder sizes.
- Shows a message when an app limits a window's size or won't let it be resized.
- Asks for Accessibility access and links to the right place in System Settings.
- Open at Login menu toggle.
- About Resizer menu item, showing the version.
- Universal app, runs on Apple silicon and Intel Macs. Requires macOS 14 or later.
