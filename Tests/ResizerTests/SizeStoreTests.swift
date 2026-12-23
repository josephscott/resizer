import XCTest
@testable import Resizer

final class SizeStoreTests: XCTestCase {
    private let suite = "ResizerTests.SizeStore"
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    private func load(_ json: String) -> [WindowSize] {
        defaults.set(Data(json.utf8), forKey: "sizes")
        return SizeStore(defaults: defaults).sizes
    }

    private func entry(_ id: UUID = UUID(), _ width: String, _ height: String) -> String {
        #"{"id":"\#(id.uuidString)","name":"n","width":\#(width),"height":\#(height)}"#
    }

    func testSavedSizesLoadUnchanged() {
        let sizes = [WindowSize(name: "720p", width: 1280, height: 720), WindowSize(width: 800, height: 600)]
        SizeStore(defaults: defaults).replaceAll(sizes)
        XCTAssertEqual(SizeStore(defaults: defaults).sizes, sizes)
    }

    func testStartsWithDefaults() {
        XCTAssertEqual(SizeStore(defaults: defaults).sizes, SizeStore.defaultSizes)
    }

    func testEmptyListStaysEmpty() {
        XCTAssertEqual(load("[]"), [])
    }

    func testDamagedEntriesAreSkipped() {
        let sizes = load("[\(entry(UUID(), "800", "600")), \(entry(UUID(), "\"wide\"", "1")), 7, null, {}, \(entry(UUID(), "1024", "768"))]")
        XCTAssertEqual(sizes.map(\.dimensionsText), ["800 × 600", "1024 × 768"])
    }

    func testUnreadableListFallsBackToDefaults() {
        for json in ["not json", "{}", "[1, 2]", ""] {
            XCTAssertEqual(load(json), SizeStore.defaultSizes, json)
        }
    }

    func testOutOfRangeSizesAreClamped() {
        XCTAssertEqual(load("[\(entry(UUID(), "-5", "99999999"))]").map(\.dimensionsText), ["100 × 16384"])
    }

    func testDuplicateIDsAreSeparated() {
        let id = UUID()
        let sizes = load("[\(entry(id, "800", "600")), \(entry(id, "900", "700"))]")
        XCTAssertEqual(sizes.first?.id, id)
        XCTAssertEqual(Set(sizes.map(\.id)).count, 2)
    }
}
