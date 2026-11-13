import AppKit

// STUB — owned by the "pick mode" task. Keep these signatures.
/// Runs "pick mode": after the user chooses a size, shows a crosshair cursor,
/// highlights the window under the pointer, and resizes the window that gets
/// clicked.
final class PickController {
    private(set) var isActive = false

    /// Enters pick mode for `size`. If already active, restarts with the new size.
    func begin(size: WindowSize) {
    }

    /// Leaves pick mode without resizing anything. Safe to call when inactive.
    func cancel() {
    }
}
