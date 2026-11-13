import AppKit

// STUB — owned by the "menu and size editor" task. Keep these signatures.
/// The "Edit Sizes" window: add, remove, rename, change and reorder sizes.
final class SizeEditorWindowController: NSWindowController {
    init(store: SizeStore) {
        super.init(window: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Brings the editor window to the front, creating it on first use.
    func show() {
    }
}
