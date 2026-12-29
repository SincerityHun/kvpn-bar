import XCTest
import CoreGraphics
@testable import KVPNCore

final class MenuPlacementTests: XCTestCase {
    private let external = CGRect(x: 0, y: 0, width: 2560, height: 1050)
    private let laptop = CGRect(x: 635, y: -795, width: 1352, height: 766)

    func testExternalDisplayUsesEightPointGap() {
        let placement = MenuPlacement(visible: external, anchorX: 2200, menuBottom: 1050)
        XCTAssertEqual(placement.frame.maxY, 1042)
        XCTAssertEqual(placement.frame.midX, 2200)
        XCTAssertEqual(placement.frame.size, MenuPlacement.size)
        XCTAssertTrue(external.contains(placement.frame))
    }

    func testLowerDisplayNeverCrossesIntoUpperDisplay() {
        let placement = MenuPlacement(visible: laptop, anchorX: 1580, menuBottom: -29)
        XCTAssertEqual(placement.frame.maxY, -37)
        XCTAssertTrue(laptop.contains(placement.frame))
        XCTAssertFalse(external.intersects(placement.frame))
    }

    func testSideEdgesAndPointer() {
        for x in [external.minX + 36, external.maxX - 36] {
            let placement = MenuPlacement(visible: external, anchorX: x, menuBottom: 1050)
            XCTAssertTrue(external.insetBy(dx: 8, dy: 8).contains(placement.frame))
            XCTAssertEqual(placement.pointerX + placement.frame.minX, x)
        }
    }

    func testNegativeOriginAndShortScreen() {
        let area = CGRect(x: -1024, y: 300, width: 1024, height: 360)
        let placement = MenuPlacement(visible: area, anchorX: -500, menuBottom: 700)
        XCTAssertTrue(area.insetBy(dx: 8, dy: 8).contains(placement.frame))
        XCTAssertEqual(placement.frame.maxY, 652)
        XCTAssertEqual(placement.frame.height, 344)
    }

    func testAutoHiddenBarUsesLowerButtonEdge() {
        let placement = MenuPlacement(visible: external, anchorX: 1900, menuBottom: 1020)
        XCTAssertEqual(placement.frame.maxY, 1012)
    }
}
