import AppKit

// STUB — owned by the "menu and size editor" task. Keep these signatures.
/// Owns the menu bar icon and its menu.
final class StatusMenuController: NSObject {
    init(store: SizeStore, onPick: @escaping (WindowSize) -> Void, onEditSizes: @escaping () -> Void) {
        super.init()
    }
}
