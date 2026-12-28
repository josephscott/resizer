import AppKit

/// Runs "pick mode": after the user chooses a size, shows a crosshair cursor,
/// highlights the window under the pointer, and resizes the window that gets
/// clicked. Shift-click resizes and stays in pick mode for more windows; Esc
/// (or a plain click) finishes.
final class PickController {
    private(set) var isActive = false

    private struct Overlay {
        let window: OverlayWindow
        let view: OverlayView
    }

    private var overlays: [Overlay] = []
    /// The screens the overlays were made for.
    private var screenFrames: [CGRect] = []
    private var size: WindowSize?
    private var snapshot: [WindowTarget] = []
    private var hovered: WindowTarget?
    private var timer: Timer?
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
    private var previousApp: NSRunningApplication?
    /// The most recent Shift-click resize; brought forward when pick mode ends.
    private var lastResized: WindowTarget?

    /// Enters pick mode for `size`. If already active, restarts with the new size.
    func begin(size: WindowSize) {
        let wasActive = isActive
        leavePickMode()

        let front = NSWorkspace.shared.frontmostApplication
        if let front, front.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp = front
        } else if !wasActive {
            previousApp = nil
        }
        if !wasActive { lastResized = nil }

        self.size = size
        snapshot = WindowLocator.snapshot()
        hovered = nil

        screenFrames = NSScreen.screens.map(\.frame)
        for screen in NSScreen.screens {
            let window = OverlayWindow(screen: screen)
            let view = OverlayView(frame: CGRect(origin: .zero, size: screen.frame.size))
            view.autoresizingMask = [.width, .height]
            view.onMouseMoved = { [weak self] in self?.updateHover() }
            view.onLeftClick = { [weak self] shift in self?.handleClick(keepGoing: shift) }
            view.onRightClick = { [weak self] in self?.cancel() }
            view.onEscape = { [weak self] in self?.cancel() }
            window.contentView = view
            window.initialFirstResponder = view
            overlays.append(Overlay(window: window, view: view))
        }

        // Must not be a cooperative activate(): if the frontmost app declines
        // to yield, Resizer would never control the cursor or receive Esc.
        NSApp.activate(ignoringOtherApps: true)
        let mouse = NSEvent.mouseLocation
        for overlay in overlays { overlay.window.orderFrontRegardless() }
        let underMouse = overlays.first { $0.window.frame.contains(mouse) } ?? overlays.first
        underMouse?.window.makeKey()
        underMouse?.window.makeFirstResponder(underMouse?.view)

        isActive = true
        installObservers()
        updateHover(force: true)

        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, self.isActive else { return }
            self.snapshot = WindowLocator.snapshot()
            self.updateHover()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Leaves pick mode without resizing anything more. Safe to call when inactive.
    func cancel() {
        guard isActive else { return }
        leavePickMode()
        returnFocus()
    }

    /// After leaving pick mode: bring forward the last Shift-clicked window,
    /// or else go back to the app that was in front before pick mode.
    private func returnFocus() {
        if let lastResized, WindowResizer.bringToFront(lastResized) { return }
        previousApp?.activate()
    }

    // MARK: Hover

    private func updateHover(force: Bool = false) {
        guard isActive else { return }
        let mouse = NSEvent.mouseLocation
        let target = WindowLocator.target(at: Geometry.quartzPoint(fromCocoa: mouse), in: snapshot)

        // Keep Esc working on whichever screen the pointer is on.
        if let current = overlays.first(where: { $0.window.frame.contains(mouse) }), !current.window.isKeyWindow {
            current.window.makeKey()
            current.window.makeFirstResponder(current.view)
        }

        if !force, target?.windowID == hovered?.windowID, target?.frame == hovered?.frame { return }
        hovered = target

        let label = size?.dimensionsText ?? ""
        let cocoaFrame = target.map { Geometry.cocoaRect(fromQuartz: $0.frame) }
        for overlay in overlays {
            if let cocoaFrame {
                let inWindow = overlay.window.convertFromScreen(cocoaFrame)
                overlay.view.setHighlight(overlay.view.convert(inWindow, from: nil), label: label)
            } else {
                overlay.view.setHighlight(nil, label: label)
            }
        }
    }

    // MARK: Click

    /// `keepGoing` (Shift held) resizes without leaving pick mode or
    /// switching apps, so more windows can be clicked.
    private func handleClick(keepGoing: Bool) {
        guard isActive, let size else { return }
        let point = Geometry.quartzPoint(fromCocoa: NSEvent.mouseLocation)
        let target = WindowLocator.target(at: point, in: WindowLocator.snapshot())

        if keepGoing {
            guard let target else { return }
            if case .success = resize(target, to: size, bringToFront: false) {
                lastResized = target
            }
            refreshAfterResize()
            return
        }

        // Leave first so the resign-active observer can't re-enter.
        leavePickMode()

        if let target, case .success = resize(target, to: size, bringToFront: true) { return }
        returnFocus()
    }

    /// Resizes and reports any problem in the HUD.
    private func resize(_ target: WindowTarget, to size: WindowSize,
                        bringToFront: Bool) -> Result<ResizeResult, ResizeError> {
        let screen = Geometry.screen(containing: target.frame)
        let outcome = WindowResizer.resize(target, to: size.cgSize, bringToFront: bringToFront)
        switch outcome {
        case .success(let result):
            if !result.isExact {
                let name = target.appName.isEmpty ? "The app" : target.appName
                let w = Int(result.actual.width.rounded())
                let h = Int(result.actual.height.rounded())
                HUD.show("\(name) limits this window to \(w) × \(h)",
                         symbolName: "exclamationmark.triangle.fill", on: screen)
            }
        case .failure(let error):
            HUD.show(error.message, symbolName: "xmark.circle.fill", on: screen)
        }
        return outcome
    }

    /// Moves the highlight to the window's new frame. Some apps settle their
    /// size a moment after the resize, so look again shortly after.
    private func refreshAfterResize() {
        snapshot = WindowLocator.snapshot()
        updateHover(force: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, self.isActive else { return }
            self.snapshot = WindowLocator.snapshot()
            self.updateHover(force: true)
        }
    }

    // MARK: Teardown / observers

    /// Idempotent. Sets `isActive = false` before anything can activate another app.
    private func leavePickMode() {
        isActive = false
        timer?.invalidate()
        timer = nil
        for observer in observers { observer.center.removeObserver(observer.token) }
        observers = []
        let wasShowing = !overlays.isEmpty
        for overlay in overlays {
            overlay.window.orderOut(nil)
        }
        // This often runs inside an overlay's own mouseDown/keyDown. Keep the
        // windows and views alive until that event has finished dispatching.
        let retired = overlays
        DispatchQueue.main.async { withExtendedLifetime(retired) {} }
        overlays = []
        snapshot = []
        hovered = nil
        size = nil
        if wasShowing { NSCursor.arrow.set() }
    }

    private func installObservers() {
        let center = NotificationCenter.default
        let workspace = NSWorkspace.shared.notificationCenter

        // The user already switched apps: leave quietly, don't pull focus back.
        observers.append((center, center.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.leavePickMode() }))
        observers.append((center, center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // Also posted when no screen changed: after a window leaves full
            // screen, it arrives late, just as pick mode starts.
            guard let self, NSScreen.screens.map(\.frame) != self.screenFrames else { return }
            self.cancel()
        }))
        observers.append((workspace, workspace.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self, self.isActive else { return }
            self.snapshot = WindowLocator.snapshot()
            self.updateHover(force: true)
        }))
    }
}
