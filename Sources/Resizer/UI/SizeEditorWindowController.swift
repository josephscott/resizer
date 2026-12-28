import AppKit

/// Table that forwards Delete / Forward Delete to its owner.
private final class SizesTableView: NSTableView {
    var onDelete: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        // 51 = Delete (backspace), 117 = Forward Delete.
        if event.keyCode == 51 || event.keyCode == 117 {
            onDelete?()
        } else {
            super.keyDown(with: event)
        }
    }
}

/// The "Edit Sizes" window: add, remove, rename, change and reorder sizes.
/// Every change is saved at once and can be undone until the window closes.
final class SizeEditorWindowController: NSWindowController, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate {
    private enum Column {
        static let name = NSUserInterfaceItemIdentifier("name")
        static let width = NSUserInterfaceItemIdentifier("width")
        static let height = NSUserInterfaceItemIdentifier("height")
    }

    private static let rowType = NSPasteboard.PasteboardType("org.josephscott.resizer.row")

    private let store: SizeStore
    private var sizes: [WindowSize] = []
    private let tableView = SizesTableView()
    private let segmentedControl = NSSegmentedControl()
    private var isWindowBuilt = false

    init(store: SizeStore) {
        self.store = store
        super.init(window: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Brings the editor window to the front, creating it on first use.
    func show() {
        buildWindowIfNeeded()
        guard let window else { return }
        if !window.isVisible {
            sizes = store.sizes
            tableView.reloadData()
            updateRemoveButton()
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    // MARK: - Window construction

    private func buildWindowIfNeeded() {
        guard !isWindowBuilt else { return }
        isWindowBuilt = true

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 320),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Edit Sizes"
        window.contentMinSize = NSSize(width: 380, height: 220)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("SizeEditorWindow")
        self.window = window

        configureTable()

        let scrollView = NSScrollView()
        scrollView.borderType = .bezelBorder
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.documentView = tableView
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        segmentedControl.segmentCount = 2
        segmentedControl.trackingMode = .momentary
        segmentedControl.segmentStyle = .smallSquare
        segmentedControl.setImage(NSImage(named: NSImage.addTemplateName), forSegment: 0)
        segmentedControl.setImage(NSImage(named: NSImage.removeTemplateName), forSegment: 1)
        segmentedControl.setWidth(28, forSegment: 0)
        segmentedControl.setWidth(28, forSegment: 1)
        segmentedControl.setToolTip("Add a size", forSegment: 0)
        segmentedControl.setToolTip("Remove selected sizes", forSegment: 1)
        segmentedControl.target = self
        segmentedControl.action = #selector(segmentClicked(_:))
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false

        let hint = NSTextField(labelWithString: "Sizes are in points. Drag rows to reorder.")
        hint.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        hint.textColor = .secondaryLabelColor
        hint.lineBreakMode = .byTruncatingTail
        hint.translatesAutoresizingMaskIntoConstraints = false
        hint.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        guard let content = window.contentView else { return }
        content.addSubview(scrollView)
        content.addSubview(segmentedControl)
        content.addSubview(hint)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            scrollView.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            scrollView.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            segmentedControl.topAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: 8),
            segmentedControl.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            segmentedControl.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),

            hint.leadingAnchor.constraint(greaterThanOrEqualTo: segmentedControl.trailingAnchor, constant: 12),
            hint.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            hint.centerYAnchor.constraint(equalTo: segmentedControl.centerYAnchor),
        ])

        sizes = store.sizes
        tableView.reloadData()
        updateRemoveButton()
    }

    private func configureTable() {
        tableView.style = .fullWidth
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.rowHeight = 24
        tableView.allowsMultipleSelection = true
        tableView.allowsColumnReordering = false
        tableView.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        tableView.draggingDestinationFeedbackStyle = .gap
        tableView.registerForDraggedTypes([Self.rowType])
        tableView.setDraggingSourceOperationMask(.move, forLocal: true)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.onDelete = { [weak self] in self?.removeSelectedRows() }

        let name = NSTableColumn(identifier: Column.name)
        name.title = "Name"
        name.minWidth = 120
        name.resizingMask = .autoresizingMask

        let width = NSTableColumn(identifier: Column.width)
        width.title = "Width"
        width.width = 90
        width.minWidth = 90
        width.maxWidth = 90
        width.resizingMask = []
        width.headerCell.alignment = .right

        let height = NSTableColumn(identifier: Column.height)
        height.title = "Height"
        height.width = 90
        height.minWidth = 90
        height.maxWidth = 90
        height.resizingMask = []
        height.headerCell.alignment = .right

        tableView.addTableColumn(name)
        tableView.addTableColumn(width)
        tableView.addTableColumn(height)
    }

    // MARK: - Data source

    func numberOfRows(in tableView: NSTableView) -> Int {
        sizes.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let tableColumn, sizes.indices.contains(row) else { return nil }
        let identifier = tableColumn.identifier

        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: identifier, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = makeCell(identifier: identifier)
        }
        cell.textField?.stringValue = text(for: sizes[row], column: identifier)
        return cell
    }

    private func makeCell(identifier: NSUserInterfaceItemIdentifier) -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = identifier

        let field = NSTextField()
        field.isEditable = true
        field.isBordered = false
        field.drawsBackground = false
        field.lineBreakMode = .byTruncatingTail
        field.usesSingleLineMode = true
        // Save when focus leaves the field (Tab, clicking elsewhere), not
        // only on Return.
        field.cell?.sendsActionOnEndEditing = true
        field.target = self
        field.action = #selector(fieldEdited(_:))
        field.translatesAutoresizingMaskIntoConstraints = false

        if identifier == Column.name {
            field.placeholderString = "Optional"
        } else {
            field.alignment = .right
            field.font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        }

        cell.addSubview(field)
        cell.textField = field
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
            field.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -2),
            field.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    private func text(for size: WindowSize, column: NSUserInterfaceItemIdentifier) -> String {
        switch column {
        case Column.name: return size.name
        case Column.width: return String(size.width)
        default: return String(size.height)
        }
    }

    // MARK: - Editing

    @objc private func fieldEdited(_ field: NSTextField) {
        let row = tableView.row(for: field)
        let column = tableView.column(for: field)
        guard sizes.indices.contains(row), tableView.tableColumns.indices.contains(column) else { return }
        let identifier = tableView.tableColumns[column].identifier
        let trimmed = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        var edited = sizes

        if identifier == Column.name {
            edited[row].name = trimmed
            field.stringValue = trimmed
        } else if let value = Int(trimmed) {
            let clamped = WindowSize.clamp(value)
            if identifier == Column.width {
                edited[row].width = clamped
            } else {
                edited[row].height = clamped
            }
            field.stringValue = String(clamped)
        } else {
            field.stringValue = text(for: sizes[row], column: identifier)
            return
        }
        change(to: edited, actionName: "Edit Size")
    }

    /// Saves a changed list and makes the change undoable. The caller updates
    /// the table.
    private func change(to newSizes: [WindowSize], actionName: String) {
        let oldSizes = sizes
        guard newSizes != oldSizes else { return }
        sizes = newSizes
        store.replaceAll(newSizes)
        guard let undoManager = window?.undoManager else { return }
        undoManager.registerUndo(withTarget: self) { $0.restore(oldSizes, actionName: actionName) }
        undoManager.setActionName(actionName)
    }

    /// Undoes or redoes a change, and selects the sizes it brought back or altered.
    private func restore(_ oldSizes: [WindowSize], actionName: String) {
        // A field still being edited may be about to disappear.
        if let editor = window?.firstResponder as? NSText, let field = editor.delegate as? NSTextField {
            field.abortEditing()
        }
        let replaced = sizes
        change(to: oldSizes, actionName: actionName)
        tableView.reloadData()
        let rows = IndexSet(sizes.indices.filter { !replaced.contains(sizes[$0]) })
        tableView.selectRowIndexes(rows, byExtendingSelection: false)
        if let first = rows.first { tableView.scrollRowToVisible(first) }
        window?.makeFirstResponder(tableView)
        updateRemoveButton()
    }

    // MARK: - Add / remove

    @objc private func segmentClicked(_ sender: NSSegmentedControl) {
        switch sender.selectedSegment {
        case 0: addSize()
        case 1: removeSelectedRows()
        default: break
        }
    }

    private func addSize() {
        window?.makeFirstResponder(nil)
        change(to: sizes + [WindowSize(name: "", width: 1920, height: 1080)], actionName: "Add Size")
        tableView.reloadData()
        let row = sizes.count - 1
        tableView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        tableView.scrollRowToVisible(row)
        tableView.editColumn(1, row: row, with: nil, select: true)
    }

    private func removeSelectedRows() {
        window?.makeFirstResponder(nil)
        let selected = tableView.selectedRowIndexes
        guard let lowest = selected.first else { return }
        let remaining = sizes.indices.filter { !selected.contains($0) }.map { sizes[$0] }
        change(to: remaining, actionName: selected.count == 1 ? "Remove Size" : "Remove Sizes")
        tableView.reloadData()
        if !sizes.isEmpty {
            tableView.selectRowIndexes(IndexSet(integer: min(lowest, sizes.count - 1)), byExtendingSelection: false)
        }
        // Keep keyboard focus in the list so arrow keys and Delete keep working.
        window?.makeFirstResponder(tableView)
        updateRemoveButton()
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updateRemoveButton()
    }

    private func updateRemoveButton() {
        segmentedControl.setEnabled(tableView.selectedRow >= 0, forSegment: 1)
    }

    // MARK: - Drag to reorder

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        let item = NSPasteboardItem()
        item.setString(String(row), forType: Self.rowType)
        return item
    }

    func tableView(_ tableView: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int, proposedDropOperation dropOperation: NSTableView.DropOperation) -> NSDragOperation {
        guard dropOperation == .above, info.draggingSource as? NSTableView === tableView else { return [] }
        return .move
    }

    func tableView(_ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int, dropOperation: NSTableView.DropOperation) -> Bool {
        let items = info.draggingPasteboard.pasteboardItems ?? []
        let dragged = IndexSet(items.compactMap { item in
            item.string(forType: Self.rowType).flatMap { Int($0) }
        }.filter { sizes.indices.contains($0) })
        guard !dragged.isEmpty else { return false }

        window?.makeFirstResponder(nil)
        let moving = dragged.map { sizes[$0] }
        // Removing rows above the drop point shifts the destination up.
        let destination = row - dragged.filter { $0 < row }.count
        var reordered = sizes.indices.filter { !dragged.contains($0) }.map { sizes[$0] }
        reordered.insert(contentsOf: moving, at: destination)
        change(to: reordered, actionName: "Reorder Sizes")
        tableView.reloadData()
        tableView.selectRowIndexes(IndexSet(integersIn: destination..<(destination + moving.count)), byExtendingSelection: false)
        return true
    }

    // MARK: - NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        window?.makeFirstResponder(nil)
        window?.undoManager?.removeAllActions()
    }
}
