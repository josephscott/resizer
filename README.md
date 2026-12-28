# Resizer

A macOS menu bar app that resizes a window to an exact size. Pick a size from the menu, then click the window.

Requires macOS 15 (Sequoia) or later, on Apple silicon or Intel. On macOS 14, use [Resizer 3.0.0](https://github.com/josephscott/resizer/releases/tag/3.0.0), the last version that runs there.

## Install

1. Open Terminal and run:

   ```bash
   d="$(mktemp -d)" && curl -fsSL -o "$d/Resizer.zip" https://github.com/josephscott/resizer/releases/latest/download/Resizer.zip && ditto -x -k "$d/Resizer.zip" "$d" && (pkill -x Resizer; rm -rf /Applications/Resizer.app) && mv "$d/Resizer.app" /Applications/ && rm -rf "$d" && open /Applications/Resizer.app
   ```

2. Click the Resizer icon in the menu bar and pick a size. macOS asks for Accessibility access. Open System Settings and turn on Resizer.

3. Pick a size again and click the window to resize.

Done.

---

## Using Resizer

- Click the menu bar icon, pick a size, then click a window. With the menu open, 1–9 picks a size.
- Hold Shift when clicking to resize more windows. Press Esc when you're done.
- Esc or right-click cancels.
- **Edit Sizes…** adds, removes, names and reorders sizes. ⌘Z undoes a change while the window is open.
- **Open at Login** starts Resizer when you log in.

Some apps have a minimum or maximum window size. When that happens Resizer shows the size the window ended up at.

## Why the Terminal command?

Resizer is not signed with an Apple Developer ID or notarized by Apple. macOS blocks apps like that when they are downloaded with a web browser. Downloading with `curl` skips that block.

To use a browser instead: download `Resizer.zip` from [Releases](https://github.com/josephscott/resizer/releases), unzip it and move Resizer to Applications. Then run:

```bash
xattr -dr com.apple.quarantine /Applications/Resizer.app
```

Or open Resizer once, then go to System Settings → Privacy & Security and click **Open Anyway**.

Rather not run a downloaded app? Build it yourself, see below.

## Why Accessibility access?

macOS only lets an app resize other apps' windows after you allow it under System Settings → Privacy & Security → Accessibility. Resizer uses it for nothing else.

## Updating

Run the install command again. It quits Resizer, replaces it and opens the new version.

Resizer does not check for updates itself. To hear about new versions, sign in to GitHub and choose **Watch → Custom → Releases** on the [project page](https://github.com/josephscott/resizer).

If resizing stops working after an update, open System Settings → Privacy & Security → Accessibility, remove Resizer with the − button, then pick a size again to turn it back on.

## Uninstall

Turn off **Open at Login** first if you turned it on. Then:

```bash
pkill -x Resizer
rm -rf /Applications/Resizer.app
defaults delete org.josephscott.Resizer
tccutil reset Accessibility org.josephscott.Resizer
```

## Build from source

Needs Xcode 16 or later, or its Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/josephscott/resizer.git
cd resizer
make install
```

That builds a universal app and copies it to /Applications. macOS does not block apps you build yourself. `make help` lists the other targets.

Builds are signed ad-hoc unless your keychain has a code signing certificate, or you set `CODESIGN_IDENTITY`. With ad-hoc signing macOS forgets the Accessibility permission after every rebuild. A self-signed certificate fixes that; `Scripts/build-app.sh` explains how to make one.

## Releasing

See [RELEASING.md](RELEASING.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## Privacy

Resizer does not connect to the network. Your sizes are stored in the macOS preferences on your Mac.

## License

MIT, see [LICENSE](LICENSE).
