import AppKit

/// What the checks know about a test window. `frame` is in Quartz coordinates
/// and comes from the window itself, not from the Accessibility API, so it
/// shows what really happened.
struct TestWindow: Codable {
    let id: CGWindowID
    let frame: CGRect
}

/// The process that shows test windows. It reads one command per line from
/// stdin, answers each with one line, and quits when stdin closes.
///
///     show <kind> <x> <y> <width> <height>    the new window
///     window <id>                             the window as it is now
///     clear                                   closes every window
///     fullscreen <id>                         enters or leaves full screen
///     freeze <seconds>                        stops responding, like a hung app
final class TestWindows {
    static let maximum = NSSize(width: 500, height: 400)
    static let minimum = NSSize(width: 450, height: 350)

    private var windows: [NSWindow] = []

    func run() {
        Thread.detachNewThread {
            while let line = readLine() {
                DispatchQueue.main.sync { print(self.answer(line.components(separatedBy: " "))) }
            }
            exit(0)
        }
        NSApp.run()
    }

    private func answer(_ command: [String]) -> String {
        switch command[0] {
        case "show":
            let numbers = command.dropFirst(2).compactMap { Double($0) }
            return describe(show(command[1], CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])))
        case "window":
            return describe(find(command[1]))
        case "clear":
            windows.forEach { $0.close() }
            windows = []
        case "fullscreen":
            find(command[1])?.toggleFullScreen(nil)
        case "freeze":
            let seconds = Double(command[1]) ?? 0
            DispatchQueue.main.async { Thread.sleep(forTimeInterval: seconds) }
        default:
            return "unknown command"
        }
        return "ok"
    }

    private func show(_ kind: String, _ frame: CGRect) -> NSWindow {
        var style: NSWindow.StyleMask = [.titled, .closable, .resizable]
        if kind == "fixed" { style.remove(.resizable) }
        let window = NSWindow(contentRect: .zero, styleMask: style, backing: .buffered, defer: false)
        window.title = "Resizer window check: \(kind)"
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        window.collectionBehavior = [.fullScreenPrimary]
        if kind == "maximum" { window.maxSize = Self.maximum }
        if kind == "minimum" { window.minSize = Self.minimum }
        window.setFrame(Geometry.cocoaRect(fromQuartz: frame), display: true)
        windows.append(window)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        return window
    }

    private func find(_ id: String) -> NSWindow? {
        windows.first { String($0.windowNumber) == id }
    }

    private func describe(_ window: NSWindow?) -> String {
        guard let window else { return "no such window" }
        let state = TestWindow(id: CGWindowID(window.windowNumber), frame: Geometry.quartzRect(fromCocoa: window.frame))
        return String(decoding: try! JSONEncoder().encode(state), as: UTF8.self)
    }
}
