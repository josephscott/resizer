import XCTest
@testable import Resizer

final class WindowPlacementTests: XCTestCase {
    /// A 1440 × 900 screen with a 25 pt menu bar, in Quartz coordinates.
    private let visible = CGRect(x: 0, y: 25, width: 1440, height: 875)

    private func origin(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGPoint {
        WindowResizer.adjustedOrigin(current: CGPoint(x: x, y: y),
                                     newSize: CGSize(width: width, height: height),
                                     visibleFrame: visible)
    }

    func testWindowThatFitsStaysPut() {
        XCTAssertEqual(origin(100, 100, 1280, 720), CGPoint(x: 100, y: 100))
    }

    func testWindowMovesOnlyAsFarAsNeeded() {
        XCTAssertEqual(origin(1000, 400, 1280, 720), CGPoint(x: 160, y: 180))
    }

    func testWindowLargerThanScreenGoesToTopLeft() {
        XCTAssertEqual(origin(300, 300, 3000, 2000), CGPoint(x: 0, y: 25))
    }

    /// An app that keeps its window at 400 × 300 when asked for 1280 × 720:
    /// placing it for its real size leaves it where it was.
    func testWindowThatStaysSmallStaysPut() {
        XCTAssertEqual(origin(1000, 400, 400, 300), CGPoint(x: 1000, y: 400))
    }

    /// Fails if a macOS version drops the private call, leaving only matching
    /// by position and size.
    func testWindowIDLookupIsAvailable() {
        XCTAssertNotNil(WindowLocator.getWindowID)
    }

    func testRejectsValuesNoWindowHas() {
        XCTAssertTrue(AXAttr.isPlausible(-1440, 0, 16384))
        XCTAssertFalse(AXAttr.isPlausible(.nan))
        XCTAssertFalse(AXAttr.isPlausible(100, .infinity))
        XCTAssertFalse(AXAttr.isPlausible(1e300))
    }
}
