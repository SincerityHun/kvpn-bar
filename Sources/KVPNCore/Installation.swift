import Foundation
import MachO

/// Resolve the running binary (including a brew bin symlink) without assuming
/// an Applications directory, a specific Cellar version, or a CPU architecture.
public enum Installation {
    public static func executableURL() throws -> URL {
        var size: UInt32 = 0
        _ = _NSGetExecutablePath(nil, &size)
        var buffer = [CChar](repeating: 0, count: Int(size))
        guard _NSGetExecutablePath(&buffer, &size) == 0 else { throw Problem("실행 경로를 찾을 수 없습니다.") }
        return URL(fileURLWithPath: String(cString: buffer)).resolvingSymlinksInPath()
    }

    static func app(containing executable: URL) -> URL? {
        let macOS = executable.deletingLastPathComponent()
        let contents = macOS.deletingLastPathComponent()
        let bundle = contents.deletingLastPathComponent()
        guard macOS.lastPathComponent == "MacOS", contents.lastPathComponent == "Contents",
              bundle.pathExtension == "app" else { return nil }
        return bundle
    }

    public static let runningApp = (try? executableURL()).flatMap { app(containing: $0) }
    public static let appURL = runningApp ?? FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Applications/KVPN Bar.app")

    static func backend(app: URL?, home: URL) -> URL {
        if let package = app?.appendingPathComponent("Contents/Resources/kaist-openconnect"),
           FileManager.default.fileExists(atPath: package.path) {
            // A broken Homebrew install should fail explicitly instead of silently
            // falling back to an unrelated personal installation.
            return package.appendingPathComponent("run")
        }
        return home.appendingPathComponent(".local/share/kaist-openconnect/kvpn")
    }
}
