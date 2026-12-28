import AppKit

/// Runs every check and prints one line for each.
final class WindowChecks {
    private struct Failure: Error {
        let reason: String
    }

    private let windows = Process()
    private let commands = Pipe()
    private let answers = Pipe()
    private var failures = 0
    /// Usable area of the main screen, in Quartz coordinates.
    private let screen = Geometry.quartzRect(fromCocoa: (NSScreen.screens.first ?? NSScreen.main!).visibleFrame)

    func run() -> Bool {
        windows.executableURL = Bundle.main.executableURL
        windows.arguments = ["--test-windows"]
        windows.standardInput = commands
        windows.standardOutput = answers
        do { try windows.run() } catch {
            print("FAIL  could not start the test windows: \(error)")
            return false
        }
        // Never hang: a stuck check must not leave windows on the screen.
        let windows = self.windows
        DispatchQueue.global().asyncAfter(deadline: .now() + 90) {
            print("FAIL  gave up after 90 seconds")
            windows.terminate()
            exit(1)
        }
        let pointer = CGEvent(source: nil)?.location
        let front = NSWorkspace.shared.frontmostApplication

        resizing()
        problems()
        picking()

        windows.terminate()
        if let pointer { CGWarpMouseCursorPosition(pointer) }
        front?.activate()
        print(failures == 0 ? "All window checks passed" : "\(failures) window checks failed")
        return failures == 0
    }

    // MARK: Checks

    private func resizing() {
        check("resizes to the exact size and stays in place") {
            let window = try self.show("normal", x: 60, y: 60)
            try self.expect(self.resize(window, 700, 480), actual: CGSize(width: 700, height: 480))
            try self.expect(window, at: window.frame.origin, size: CGSize(width: 700, height: 480))
        }
        check("moves a window that would leave the screen") {
            let window = try self.show("normal", x: self.screen.width - 420, y: self.screen.height - 320)
            try self.expect(self.resize(window, 700, 480), actual: CGSize(width: 700, height: 480))
            try self.expect(window, at: CGPoint(x: self.screen.maxX - 700, y: self.screen.maxY - 480),
                            size: CGSize(width: 700, height: 480))
        }
        check("reports a window's largest size and places it for that") {
            // 700 wide would leave the screen; the 500 it stops at does not.
            let window = try self.show("maximum", x: self.screen.width - 550, y: 60)
            try self.expect(self.resize(window, 700, 480), actual: TestWindows.maximum)
            try self.expect(window, at: window.frame.origin, size: TestWindows.maximum)
        }
        check("reports a window's smallest size") {
            let window = try self.show("minimum", x: 60, y: 60, width: 600, height: 450)
            try self.expect(self.resize(window, 200, 200), actual: TestWindows.minimum)
            try self.expect(window, at: window.frame.origin, size: TestWindows.minimum)
        }
        check("picks the right one of two windows in the same place") {
            let behind = try self.show("normal", x: 60, y: 60)
            let front = try self.show("normal", x: 60, y: 60)
            try self.expect(self.resize(behind, 700, 480), actual: CGSize(width: 700, height: 480))
            try self.expect(behind, at: behind.frame.origin, size: CGSize(width: 700, height: 480))
            try self.expect(front, at: front.frame.origin, size: front.frame.size)
        }
    }

    private func problems() {
        check("refuses a window with a fixed size") {
            let window = try self.show("fixed", x: 60, y: 60)
            try self.expect(self.resize(window, 700, 480), error: .notResizable)
            try self.expect(window, at: window.frame.origin, size: window.frame.size)
        }
        check("refuses a full-screen window") {
            let window = try self.show("normal", x: 60, y: 60)
            _ = try self.ask("fullscreen \(window.id)")
            self.wait(2)
            defer {
                _ = try? self.ask("fullscreen \(window.id)")
                self.wait(2)
            }
            try self.expect(self.resize(window, 700, 480), error: .fullScreen)
        }
        check("notices a window that has closed") {
            let window = try self.show("normal", x: 60, y: 60)
            let target = try self.target(window)
            _ = try self.ask("clear")
            self.wait(0.3)
            try self.expect(WindowResizer.resize(target, to: CGSize(width: 700, height: 480)), error: .windowNotFound)
        }
        check("does not wait long for a frozen app") {
            let window = try self.show("normal", x: 60, y: 60)
            let target = try self.target(window)
            _ = try self.ask("freeze 4")
            self.wait(0.3)
            let start = Date()
            let result = WindowResizer.resize(target, to: CGSize(width: 700, height: 480))
            let seconds = Date().timeIntervalSince(start)
            guard case .failure = result else { throw Failure(reason: "resized a frozen window") }
            guard seconds < 2 else { throw Failure(reason: "took \(seconds) seconds") }
        }
    }

    /// The whole path a person takes, with a real pointer and real clicks.
    private func picking() {
        let size = WindowSize(width: 700, height: 480)
        check("a click works right after a window leaves full screen") {
            let window = try self.show("normal", x: 60, y: 60)
            for _ in 1...2 {
                _ = try self.ask("fullscreen \(window.id)")
                self.wait(2)
            }
            let picker = PickController()
            defer { picker.cancel() }
            picker.begin(size: size)
            try self.click(window, picker)
            try self.expect(window, at: window.frame.origin, size: size.cgSize)
        }
        check("a click resizes the window under the pointer") {
            let window = try self.show("normal", x: 60, y: 60)
            let picker = PickController()
            defer { picker.cancel() }
            picker.begin(size: size)
            try self.click(window, picker)
            guard !picker.isActive else { throw Failure(reason: "still picking after the click") }
            try self.expect(window, at: window.frame.origin, size: size.cgSize)
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == self.windows.processIdentifier else {
                throw Failure(reason: "the resized window's app is not in front")
            }
        }
        check("Shift-click keeps going, then Esc finishes") {
            let first = try self.show("normal", x: 60, y: 60)
            let second = try self.show("normal", x: 800, y: 60)
            let picker = PickController()
            defer { picker.cancel() }
            picker.begin(size: size)
            for window in [first, second] {
                try self.click(window, picker, flags: .maskShift)
                guard picker.isActive else { throw Failure(reason: "stopped picking after a Shift-click") }
                try self.expect(window, at: window.frame.origin, size: size.cgSize)
            }
            try self.pressEscape(picker)
        }
        check("Esc changes nothing") {
            let window = try self.show("normal", x: 60, y: 60)
            let picker = PickController()
            defer { picker.cancel() }
            picker.begin(size: size)
            self.wait(0.3)
            try self.pressEscape(picker)
            try self.expect(window, at: window.frame.origin, size: window.frame.size)
        }
    }

    // MARK: Helpers

    private func check(_ name: String, _ body: () throws -> Void) {
        do {
            _ = try ask("clear")
            try body()
            print("ok    \(name)")
        } catch {
            failures += 1
            print("FAIL  \(name): \((error as? Failure)?.reason ?? "\(error)")")
        }
    }

    /// Handles events for a while, so the overlay and clicks work.
    private func wait(_ seconds: TimeInterval) {
        let end = Date(timeIntervalSinceNow: seconds)
        while Date() < end {
            if let event = NSApp.nextEvent(matching: .any, until: end, inMode: .default, dequeue: true) {
                NSApp.sendEvent(event)
            }
        }
    }

    private func ask(_ command: String) throws -> String {
        commands.fileHandleForWriting.write(Data((command + "\n").utf8))
        var line = Data()
        while true {
            let byte = answers.fileHandleForReading.readData(ofLength: 1)
            guard !byte.isEmpty else { throw Failure(reason: "the test windows quit") }
            if byte[0] == 10 { return String(decoding: line, as: UTF8.self) }
            line.append(byte)
        }
    }

    private func window(_ command: String) throws -> TestWindow {
        try JSONDecoder().decode(TestWindow.self, from: Data(ask(command).utf8))
    }

    /// Opens a window; `x` and `y` are from the screen's usable top-left corner.
    /// Returns once it is on the screen and its app is in front: an app that
    /// comes forward later would end pick mode, as it should.
    private func show(_ kind: String, x: CGFloat, y: CGFloat,
                      width: CGFloat = 400, height: CGFloat = 300) throws -> TestWindow {
        let window = try self.window("show \(kind) \(screen.minX + x) \(screen.minY + y) \(width) \(height)")
        let end = Date(timeIntervalSinceNow: 5)
        while WindowLocator.snapshot().first?.windowID != window.id
            || NSWorkspace.shared.frontmostApplication?.processIdentifier != windows.processIdentifier {
            guard Date() < end else { throw Failure(reason: "the test window did not come to the front") }
            wait(0.05)
        }
        wait(0.3)
        return window
    }

    /// The test window as Resizer sees it.
    private func target(_ window: TestWindow) throws -> WindowTarget {
        guard let target = WindowLocator.snapshot().first(where: { $0.windowID == window.id }) else {
            throw Failure(reason: "Resizer does not see the window")
        }
        return target
    }

    private func resize(_ window: TestWindow, _ width: CGFloat, _ height: CGFloat) throws -> Result<ResizeResult, ResizeError> {
        WindowResizer.resize(try target(window), to: CGSize(width: width, height: height))
    }

    private func click(_ window: TestWindow, _ picker: PickController, flags: CGEventFlags = []) throws {
        let point = CGPoint(x: window.frame.midX, y: window.frame.midY)
        CGWarpMouseCursorPosition(point)
        wait(0.3)
        // Only ever click on the overlay, and only above a test window, so a
        // failed check can't touch anything else on the screen.
        guard picker.isActive, NSApp.windows.contains(where: { $0 is OverlayWindow && $0.isVisible }) else {
            throw Failure(reason: "pick mode is not showing")
        }
        guard WindowLocator.target(at: point, in: WindowLocator.snapshot())?.windowID == window.id,
              let pointer = CGEvent(source: nil)?.location, hypot(pointer.x - point.x, pointer.y - point.y) < 2 else {
            throw Failure(reason: "the pointer is not on the test window; leave the mouse alone during the checks")
        }
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
        wait(0.6)
    }

    private func pressEscape(_ picker: PickController) throws {
        guard picker.isActive, NSApp.isActive, NSApp.keyWindow is OverlayWindow else {
            throw Failure(reason: "pick mode does not have the keyboard")
        }
        for down in [true, false] {
            CGEvent(keyboardEventSource: nil, virtualKey: 53, keyDown: down)?.post(tap: .cghidEventTap)
        }
        wait(0.4)
        guard !picker.isActive else { throw Failure(reason: "Esc did not finish") }
    }

    private func expect(_ result: Result<ResizeResult, ResizeError>, actual: CGSize) throws {
        switch result {
        case .success(let resized) where same(resized.actual, actual): return
        case .success(let resized): throw Failure(reason: "reported \(resized.actual), expected \(actual)")
        case .failure(let error): throw Failure(reason: "failed with \(error), expected \(actual)")
        }
    }

    private func expect(_ result: Result<ResizeResult, ResizeError>, error expected: ResizeError) throws {
        switch result {
        case .failure(expected): return
        case .failure(let error): throw Failure(reason: "failed with \(error), expected \(expected)")
        case .success(let resized): throw Failure(reason: "resized to \(resized.actual), expected \(expected)")
        }
    }

    /// Asks the window itself where it is now.
    private func expect(_ window: TestWindow, at origin: CGPoint, size: CGSize) throws {
        let frame = try self.window("window \(window.id)").frame
        guard same(frame.size, size), abs(frame.minX - origin.x) < 1, abs(frame.minY - origin.y) < 1 else {
            throw Failure(reason: "the window is at \(frame), expected \(CGRect(origin: origin, size: size))")
        }
    }

    private func same(_ a: CGSize, _ b: CGSize) -> Bool {
        abs(a.width - b.width) < 1 && abs(a.height - b.height) < 1
    }
}
