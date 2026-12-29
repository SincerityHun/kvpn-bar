import XCTest
@testable import KVPNCore

final class InstallationTests: XCTestCase {
    func testBrewAndStandaloneLocations() {
        for prefix in ["/opt/homebrew/Cellar/kvpn-bar/0.3.0/libexec", "/usr/local/Cellar/kvpn-bar/0.3.0/libexec", "/Users/test/Applications"] {
            let app = URL(fileURLWithPath: prefix + "/KVPN Bar.app")
            for binary in ["kvpnctl", "KVPNBar"] {
                let path = app.appendingPathComponent("Contents/MacOS/" + binary)
                XCTAssertEqual(Installation.app(containing: path)?.path, app.path)
            }
        }
        XCTAssertNil(Installation.app(containing: URL(fileURLWithPath: "/build/debug/kvpnctl")))
    }

    func testBundledBackendTakesPriority() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let app = root.appendingPathComponent("KVPN Bar.app")
        let package = app.appendingPathComponent("Contents/Resources/kaist-openconnect")
        XCTAssertEqual(Installation.backend(app: app, home: root).path, root.path + "/.local/share/kaist-openconnect/kvpn")
        try FileManager.default.createDirectory(at: package, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        XCTAssertEqual(Installation.backend(app: app, home: root).path, package.path + "/run")
    }
}
