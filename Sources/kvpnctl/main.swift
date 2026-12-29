import Foundation
import KVPNCore

let args = Array(CommandLine.arguments.dropFirst())
let usage = """
KVPN Bar  ·  KAIST VPN for macOS
  kvpn-bar [--auto-sms | --no-auto-sms]  kaist-openconnect 실행
  kvpn-bar menu                         메뉴바와 별도로 상태 창 열기
  kvpn-bar status [--json]              로컬 터널 상태
  kvpn-bar watch                        3초마다 상태 갱신
  kvpn-bar connect [-d] [--no-auto-sms | --auto-sms]
                                    연결 시작 (-d 인증 완료 후 백그라운드)
  kvpn-bar attach                       관리 중인 터미널로 돌아가기
  kvpn-bar disconnect                   관리 중인 연결 종료
  kvpn-bar reconnect [-d]               종료 후 다시 로그인
  kvpn-bar --version                  설치 버전
  kvpn-bar logs                         최근 상태 변화
  kvpn-bar --forget                     저장된 로그인 정보 삭제
"""
func run() throws {
    switch args.first {
    case "menu" where args.count == 1:
        let app = Installation.appURL
        try Manager.replace("/usr/bin/open", [app.path, "--args", "--show-panel"])
    case "--version" where args.count == 1:
        let version = Bundle(url: Installation.appURL)?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        print("KVPN Bar " + (version ?? "development"))
    case "status", "watch":
        guard args.count == 1 || args == ["status", "--json"] else { throw Problem(usage) }
        repeat {
            let state = Manager.state()
            if args.first == "watch" && isatty(STDOUT_FILENO) == 1 { print("\u{1b}[2J\u{1b}[H", terminator: "") }
            if args.contains("--json") { print(try state.json()) } else { print(state.summary) }
            if state.phase == .unavailable && args.first == "status" { exit(1) }
            if args.first == "status" { return }
            fflush(stdout)
            Thread.sleep(forTimeInterval: 3)
        } while true
    case "connect", "reconnect":
        let flags = Array(args.dropFirst())
        let auth = flags.filter { $0 != "-d" }
        guard flags.filter({ $0 == "-d" }).count <= 1,
              [[], ["--auto-sms"], ["--no-auto-sms"]].contains(auth) else { throw Problem(usage) }
        try Manager.start(args: auth, detach: flags.contains("-d"), cli: Installation.executableURL(), reconnect: args.first == "reconnect")
    case "disconnect" where args.count == 1:
        try Manager.disconnect()
        print("연결을 종료했습니다.")
    case "attach" where args.count == 1:
        try Manager.attach()
    case "logs" where args.count == 1:
        print((try? String(contentsOf: Manager.events, encoding: .utf8)) ?? "기록이 없습니다.")
    case "_detach" where args.count == 2:
        if let owner = Int(args[1]) { Manager.detachWhenReady(owner) }
    case "--help", "-h", "help":
        print(usage)
    case nil, "--auto-sms", "--no-auto-sms", "--forget", "forget":
        if !args.contains("--forget") && !args.contains("forget") && Manager.state().phase != .offline {
            throw Problem("이미 연결이 있거나 상태를 확인할 수 없습니다. kvpn status로 확인하세요.")
        }
        try Manager.replace(Manager.original, args)
    default: throw Problem(usage)
    }
}
do { try run() } catch {
    fputs("kvpn-bar: \(error.localizedDescription)\n", stderr)
    exit(1)
}
