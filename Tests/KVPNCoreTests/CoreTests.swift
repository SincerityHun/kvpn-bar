import XCTest
@testable import KVPNCore

final class CoreTests: XCTestCase {
    let link = """
    utun3: flags=8051<UP,POINTOPOINT,RUNNING,MULTICAST> mtu 1400
        inet 10.1.1.2 --> 10.1.1.2 netmask 0xffffffff
    """
    let routes = "10/8 10.1.1.2 UGSc utun3\n10.1.1.2 10.1.1.2 UH utun3"
    let counters = "utun3 1400 <Link#22> 45 0 678901 300 0 5432 0"
    func testClock() {
        XCTAssertEqual(Tunnel.elapsed("03:07"), 187)
        XCTAssertEqual(Tunnel.elapsed("1-03:07:00"), 97620)
        XCTAssertNil(Tunnel.elapsed("x:33"))
        XCTAssertNil(Tunnel.elapsed("123"))
    }
    func testHost() {
        let row = "511 510 05:20 openconnect /usr/bin/openconnect --protocol=nc kvpn.kaist.ac.kr"
        XCTAssertEqual(Tunnel.parse(row)?.pid, 511)
        XCTAssertNil(Tunnel.parse(row + ".invalid"))
        XCTAssertNil(Tunnel.parse(row.replacingOccurrences(of: "openconnect", with: "someotherclient")))
        XCTAssertNil(Tunnel.parse("invalid"))
    }
    func testConfigured() throws {
        var s = VPNState(.connecting)
        Probe.applyNetwork(&s, routes: routes, interfaces: link, counters: counters)
        XCTAssertEqual(s.phase, .configured)
        XCTAssertEqual(s.received, 678901)
        XCTAssertEqual(s.sent, 5432)
        XCTAssertEqual(s.address, "10.1.1.2")
        let json = try s.json()
        XCTAssertTrue(json.contains("\"sessionExpiresAt\":null"))
        XCTAssertTrue(json.contains("\"reachabilityTested\":false"))
    }
    func testAmbiguous() {
        var s = VPNState(.connecting)
        Probe.applyNetwork(&s, routes: routes + "\n172.16 10.0.0.1 UGSc utun10", interfaces: link, counters: counters)
        XCTAssertEqual(s.phase, .uncertain)
        XCTAssertNil(s.interface)
        XCTAssertNil(s.received)
    }
    func testMissingInterfaceOrRoute() {
        for (r,i) in [("",link), (routes,""), (routes,link.replacingOccurrences(of: "UP,", with: "")), (routes,link.replacingOccurrences(of: "utun3", with: "utun33"))] {
            var s = VPNState(.connecting)
            Probe.applyNetwork(&s, routes: r, interfaces: i, counters: counters)
            XCTAssertNotEqual(s.phase, .configured)
            XCTAssertNil(s.interface)
        }
    }
    func testOffline() throws {
        let s = VPNState(.offline)
        XCTAssertFalse(s.managed)
        XCTAssertNil(s.elapsed)
        XCTAssertEqual(s.elapsedText, "—")
        XCTAssertTrue(try s.json().contains("offline"))
    }
}

extension CoreTests {
    func testThirtyMinuteWarning() {
        var s = VPNState(.configured)
        for (elapsed, expected) in [(34199, false), (34200, true), (35999, true), (36000, false), (36100, false)] {
            s.elapsed = elapsed
            XCTAssertEqual(SessionEstimate(s, hours: 10)?.warn, expected)
        }
    }
    func testLocalEstimate() throws {
        var s = VPNState(.configured)
        s.elapsed = 34200
        let when = Date(timeIntervalSince1970: 100000)
        let estimate = try XCTUnwrap(SessionEstimate(s, hours: 10, now: when))
        XCTAssertEqual(estimate.deadline.timeIntervalSince1970, 101800)
        XCTAssertEqual(estimate.minutesLeft, 30)
        XCTAssertEqual(SessionEstimate(s, hours: 12)?.warn, false)
        XCTAssertTrue(try s.json().contains("\"sessionExpiresAt\":null"))
        XCTAssertTrue(try s.json().contains("estimatedExpiry"))
        s.phase = .offline
        XCTAssertNil(SessionEstimate(s))
        XCTAssertFalse(try s.json().contains("estimatedExpiry"))
    }
}
