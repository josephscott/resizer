import AppKit

/// Borderless full-screen window that hosts the dim/highlight layers.
final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(screen: NSScreen) {
        super.init(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        setFrame(screen.frame, display: false)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        level = .screenSaver
        // Explicit: transparent regions must still swallow clicks.
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }
}

/// Layer-backed view: a dim layer with a cut-out, an accent highlight and a size badge.
final class OverlayView: NSView {
    var onMouseMoved: (() -> Void)?
    /// The argument is true when Shift was held.
    var onLeftClick: ((Bool) -> Void)?
    var onRightClick: (() -> Void)?
    var onEscape: (() -> Void)?

    private let dimLayer = CAShapeLayer()
    private let highlightLayer = CAShapeLayer()
    private let badgeLayer = CALayer()
    private let textLayer = CATextLayer()

    private static let badgeFont = NSFont.monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
    private var lastRect: CGRect?
    private var lastLabel = ""

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = true

        dimLayer.fillRule = .evenOdd
        highlightLayer.lineWidth = 2
        highlightLayer.isHidden = true
        badgeLayer.backgroundColor = NSColor.black.withAlphaComponent(0.7).cgColor
        badgeLayer.isHidden = true
        textLayer.alignmentMode = .center
        badgeLayer.addSublayer(textLayer)

        layer?.addSublayer(dimLayer)
        layer?.addSublayer(highlightLayer)
        layer?.addSublayer(badgeLayer)
        applyColors()
        relayout()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: Layout

    override func layout() {
        super.layout()
        relayout()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        relayout()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColors()
    }

    private func applyColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            dimLayer.fillColor = NSColor.black.withAlphaComponent(0.1).cgColor
            highlightLayer.fillColor = NSColor.controlAccentColor.withAlphaComponent(0.18).cgColor
            highlightLayer.strokeColor = NSColor.controlAccentColor.cgColor
        }
    }

    private func relayout() {
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dimLayer.frame = bounds
        highlightLayer.frame = bounds
        textLayer.contentsScale = scale
        badgeLayer.contentsScale = scale
        applyHighlight(lastRect, label: lastLabel)
        CATransaction.commit()
    }

    // MARK: Highlight

    /// `rectInView` is in this view's coordinates (bottom-left origin); nil hides the highlight.
    func setHighlight(_ rectInView: CGRect?, label: String) {
        lastRect = rectInView
        lastLabel = label
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        applyHighlight(rectInView, label: label)
        CATransaction.commit()
    }

    private func applyHighlight(_ rect: CGRect?, label: String) {
        let full = CGMutablePath()
        full.addRect(bounds)

        guard let rect, rect.intersects(bounds) else {
            dimLayer.path = full
            highlightLayer.isHidden = true
            badgeLayer.isHidden = true
            return
        }

        let rounded = CGPath(roundedRect: rect, cornerWidth: 10, cornerHeight: 10, transform: nil)
        full.addPath(rounded)
        dimLayer.path = full
        highlightLayer.path = rounded
        highlightLayer.isHidden = false

        // Only the screen containing the highlight's center shows the badge.
        guard bounds.contains(CGPoint(x: rect.midX, y: rect.midY)) else {
            badgeLayer.isHidden = true
            return
        }
        let attributed = NSAttributedString(string: label, attributes: [
            .font: Self.badgeFont,
            .foregroundColor: NSColor.white,
        ])
        let textSize = attributed.size()
        let textW = ceil(textSize.width), textH = ceil(textSize.height)
        let badgeSize = CGSize(width: textW + 24, height: textH + 12)
        badgeLayer.bounds = CGRect(origin: .zero, size: badgeSize)
        badgeLayer.position = CGPoint(x: rect.midX, y: rect.midY)
        badgeLayer.cornerRadius = badgeSize.height / 2
        textLayer.string = attributed
        textLayer.frame = CGRect(x: 12, y: 6, width: textW, height: textH)
        badgeLayer.isHidden = false
    }

    // MARK: Cursor

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseMoved, .cursorUpdate, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func cursorUpdate(with event: NSEvent) {
        NSCursor.crosshair.set()
    }

    // MARK: Events

    override func mouseMoved(with event: NSEvent) {
        NSCursor.crosshair.set()
        onMouseMoved?()
    }

    override func mouseDown(with event: NSEvent) {
        onLeftClick?(event.modifierFlags.contains(.shift))
    }

    override func rightMouseDown(with event: NSEvent) {
        onRightClick?()
    }

    override func keyDown(with event: NSEvent) {
        // Swallow every key (no super, so no beep); Esc cancels.
        if event.keyCode == 53 { onEscape?() }
    }
}
