import AppKit
import XCTest
@testable import Resizer

/// Drives the Edit Sizes window through its real table, fields and undo.
final class SizeEditorTests: XCTestCase {
    private let suite = "SizeEditorTests"
    private let sizes = [
        WindowSize(name: "A", width: 800, height: 600),
        WindowSize(name: "B", width: 1280, height: 720),
        WindowSize(name: "C", width: 1920, height: 1080),
    ]
    private var store: SizeStore!
    private var editor: SizeEditorWindowController!
    private var table: NSTableView!

    override func setUp() {
        _ = NSApplication.shared
        UserDefaults().removePersistentDomain(forName: suite)
        store = SizeStore(defaults: UserDefaults(suiteName: suite)!)
        store.replaceAll(sizes)
        editor = SizeEditorWindowController(store: store)
        editor.show()
        table = editor.window!.contentView!.subviews.lazy.compactMap { ($0 as? NSScrollView)?.documentView as? NSTableView }.first
        finishEvent()
    }

    override func tearDown() {
        editor.close()
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func testRemovedSizesComeBackInPlace() {
        remove([0, 2])
        XCTAssertEqual(store.sizes, [sizes[1]])
        send("undo:")
        XCTAssertEqual(store.sizes, sizes)
        XCTAssertEqual(table.numberOfRows, 3)
        XCTAssertEqual(table.selectedRowIndexes, [0, 2])
        send("redo:")
        XCTAssertEqual(store.sizes, [sizes[1]])
    }

    func testUndoKeepsLaterEdits() {
        remove([0])
        type("B2", row: 0, column: 0)
        XCTAssertEqual(store.sizes.map(\.name), ["B2", "C"])
        send("undo:")
        XCTAssertEqual(store.sizes.map(\.name), ["B", "C"])
        send("undo:")
        XCTAssertEqual(store.sizes, sizes)
        send("redo:")
        send("redo:")
        XCTAssertEqual(store.sizes.map(\.name), ["B2", "C"])
    }

    func testUndoWhileEditingTheSizeJustAdded() {
        let buttons = editor.window!.contentView!.subviews.lazy.compactMap { $0 as? NSSegmentedControl }.first!
        buttons.trackingMode = .selectOne // a momentary control only keeps its segment during a click
        buttons.selectedSegment = 0
        buttons.sendAction(buttons.action, to: buttons.target)
        finishEvent()
        XCTAssertEqual(store.sizes.count, 4)
        XCTAssertTrue(editor.window!.firstResponder is NSText)
        send("undo:")
        XCTAssertEqual(store.sizes, sizes)
        XCTAssertEqual(table.numberOfRows, 3)
    }

    func testClosingForgetsUndo() {
        remove([0])
        XCTAssertTrue(editor.window!.undoManager!.canUndo)
        editor.close()
        XCTAssertFalse(editor.window!.undoManager!.canUndo)
    }

    // MARK: Helpers

    private func remove(_ rows: IndexSet) {
        table.selectRowIndexes(rows, byExtendingSelection: false)
        editor.window!.makeFirstResponder(table)
        table.keyDown(with: NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: editor.window!.windowNumber,
            context: nil, characters: "\u{7f}", charactersIgnoringModifiers: "\u{7f}", isARepeat: false, keyCode: 51)!)
        finishEvent()
    }

    private func type(_ text: String, row: Int, column: Int) {
        table.editColumn(column, row: row, with: nil, select: true)
        (editor.window!.firstResponder as! NSTextView).insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
        finishEvent()
        editor.window!.makeFirstResponder(table)
        finishEvent()
    }

    /// What ⌘Z and ⇧⌘Z do: the action goes up from the focused view.
    private func send(_ action: String) {
        XCTAssertTrue(editor.window!.firstResponder!.tryToPerform(Selector(action), with: nil))
        finishEvent()
    }

    /// Undo groups changes by event, so let the current one end.
    private func finishEvent() {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
    }
}
