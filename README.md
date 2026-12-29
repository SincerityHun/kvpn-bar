# KVPN Bar 0.3.0

기존 [kaist-openconnect](https://github.com/predict-woo/kaist-openconnect)와 함께 쓰는 macOS 메뉴바 앱 및 CLI입니다. 비공식 프로젝트이며 KAIST의 공식 배포판이 아닙니다.

## Homebrew로 설치

이 저장소와 [설치용 Tap](https://github.com/SincerityHun/homebrew-tap) 모두에 GitHub 읽기 권한이 필요합니다. macOS 13 이상, Homebrew, Swift 5.9 이상과 호환되는 Xcode 또는 Command Line Tools를 준비하세요. 설치할 때 Mac에서 소스를 빌드하고 로컬 서명합니다.

비공개 소스를 내려받으려면 [Homebrew의 Git 인증 안내](https://docs.brew.sh/FAQ#how-do-i-authenticate-private-git-source-downloads)에 따라 GitHub CLI로 인증하세요. GitHub CLI가 없으면 `brew install gh`로 설치하세요. 이미 로그인되어 있으면 로그인 단계는 건너뜁니다. `setup-git`은 GitHub.com에 대한 Git 인증 도우미를 설정합니다.

```sh
gh auth status --hostname github.com
gh auth login --hostname github.com --git-protocol https
gh auth setup-git --hostname github.com
```

설치 시 이 패키지만 신뢰하도록 지정합니다. 구버전 Homebrew에서 `brew trust`를 지원하지 않으면 해당 줄을 생략하세요.

```sh
brew tap sincerityhun/tap
brew trust --formula sincerityhun/tap/kvpn-bar
brew install sincerityhun/tap/kvpn-bar
kvpn-bar menu
```

메뉴바 방패 아이콘에서 연결하세요. `kvpn-bar menu`는 별도 상태 창도 엽니다. Homebrew가 OpenConnect, tmux, Python과 인증용 원본 프로그램을 준비합니다. 원본의 별도 설치가 필요 없고 기존 `kvpn` 명령을 변경하지 않습니다. 앱은 Homebrew 설치 경로에 있으므로 응용 프로그램 폴더에 직접 복사할 필요가 없습니다.

- 업데이트 전 메뉴바에서 앱을 종료한 후 `brew update`, `brew upgrade sincerityhun/tap/kvpn-bar`, `kvpn-bar menu`를 순서대로 실행하세요.
- 삭제하려면 관리 중인 연결을 종료하고 로그인 시 자동 실행을 끈 후 앱을 종료하고 `brew uninstall kvpn-bar`를 실행하세요. 상태 기록과 원본 로그인 정보는 유지됩니다.
- 0.2.x 로컬 설치가 있다면 기존 소스 폴더에서 `./scripts/install.sh --restore`로 원래 명령을 복원할 수 있습니다. 이전 앱을 종료한 뒤 새 앱을 실행하세요.

## 지금 사용하기

메뉴바에 자리가 부족해 방패 아이콘을 찾을 수 없으면 터미널에서 `kvpn-bar menu`를 실행하세요. 앱이 이미 실행 중일 때 Finder에서 앱을 다시 열어도 별도 상태 창이 표시됩니다. 노치가 있는 화면에서는 오른쪽에 배치하고, 공간이 부족하면 시간 표시를 자동으로 줄입니다.

방패 아이콘을 누르면 클릭한 화면의 메뉴바 아래에 상태 창이 열립니다. 방패를 다시 누르거나 Esc를 누르면 닫힙니다. 여기에서 연결 상태, OpenConnect 실행 시간, 인터페이스와 누적 수신·송신량을 확인할 수 있습니다. 눈 모양 버튼으로 가려진 VPN 주소를 표시합니다. 시간은 시·분 단위로 표시되며, 팝오버에는 초까지 표시됩니다.

- **외부 연결 · 읽기 전용**은 기존에 실행 중인 VPN입니다. 원래 연결을 시작한 터미널에서 관리하세요. 이 앱은 외부 프로세스를 종료하지 않습니다.
- **연결 안 됨**일 때 메뉴에서 **KAIST VPN 연결**을 누르면 Apple 터미널이 열립니다. 계정, 2차 인증, 관리자 인증을 원래 kvpn의 안내에 따라 완료하세요. 터널이 확인되고 tmux가 분리되면 터미널을 닫아도 됩니다. 로그인 중에는 Control-C로 취소할 수 있습니다.
- 새 앱 또는 `kvpn-bar connect`로 시작한 연결은 메뉴에서 **다시 연결** 또는 **연결 종료**를 선택할 수 있습니다. 다시 연결하면 기존 터널을 먼저 종료하며, 원격 작업이 끊길 수 있습니다. 재로그인이 필요합니다.
- 앱 종료 후에도 관리 중인 VPN은 유지됩니다. 인증 도중 창을 닫았다면 `kvpn-bar attach`로 돌아가세요. 백그라운드 연결을 끝낼 때는 `kvpn-bar disconnect`를 사용하세요.

## 터미널

| 명령 | 동작 |
| --- | --- |
| `kvpn-bar menu` | 독립된 KVPN Bar 상태 창 열기 |
| `kvpn-bar status` | 로컬 터널 상태와 통계 표시 |
| `kvpn-bar status --json` | 스크립트용 JSON 출력. VPN 주소가 포함될 수 있음 |
| `kvpn-bar watch` | 3초 간격 갱신. Control-C로 조회만 종료 |
| `kvpn-bar connect -d` | 인증하고 터널이 준비되면 백그라운드로 전환 |
| `kvpn-bar connect -d --no-auto-sms` | 문자나 이메일 인증번호 직접 입력 |
| `kvpn-bar connect` | 관리 터미널을 계속 표시. Ctrl-B를 누른 후 D로 분리 |
| `kvpn-bar attach` | 관리 터미널 다시 열기 |
| `kvpn-bar disconnect` | 앱이 시작한 연결에만 정상 종료 요청 |
| `kvpn-bar reconnect -d` | 관리 중인 연결 종료 후 재로그인 |
| `kvpn-bar logs` | 최근 상태 변화 및 UTC 시각 표시 |
| `kvpn-bar`, `kvpn-bar --no-auto-sms` | 기존 클라이언트로 직접 연결. 메뉴에서는 읽기 전용 |
| `kvpn-bar --forget` | 원본 클라이언트의 저장된 로그인 정보 삭제 |

## 설정 및 동작 범위

톱니바퀴에서 로그인 시 앱 열기, 메뉴바 시간 표시, 인증번호 직접 입력, 알림을 설정합니다. 로그인 시 앱 열기와 알림은 기본적으로 꺼져 있습니다. 문자 자동 입력과 키체인 처리는 기존 프로그램에 맡깁니다. 이 앱은 비밀번호나 일회용 코드를 받아서 저장하지 않습니다. 직접 입력 모드는 메시지 접근 권한 없이 사용할 수 있습니다.

앱은 5초마다, 메뉴를 열 때, 잠자기에서 깨어날 때 로컬 상태를 다시 확인합니다. `연결됨`은 KAIST용 OpenConnect 프로세스와 활성 IPv4 터널, 경로가 확인된 상태를 뜻합니다. 원격 서버에 시험 패킷을 보내지 않으므로 네트워크 장애 중에도 표시가 유지될 수 있습니다. 다른 터널이 동시에 활성화되면 주소나 통계를 잘못 표시하지 않도록 일부 정보를 숨깁니다. 통계는 인터페이스 기준이며 재생성되면 초기화됩니다.

일시적인 통신 장애에는 OpenConnect의 기본 복구 동작을 사용합니다. 서버가 제공하는 만료 시각은 확인되지 않았습니다. 앱과 CLI는 사용자가 가정한 접속 시간(기본 10시간)에서 OpenConnect 실행 시간을 빼 예상 만료 시각과 남은 시간을 표시합니다. 설정에서 1~24시간으로 조정할 수 있습니다. JSON에서는 `sessionExpiresAt`은 계속 null이고 `estimatedExpiry`가 예상 만료 시각입니다.

예상 만료 전 마지막 30분에 메뉴바가 경고 아이콘으로 바뀝니다. 설정에서 **만료 30분 전 및 상태 변경 알림**을 켜고 macOS에서 허용하면 앱이 실행 중일 때 알림도 보냅니다. 알림을 누르면 상태 창을 엽니다. 자동 연장과 무인 재로그인은 수행하지 않습니다. 알림 설정에서 고른 실행 시간에 도달하면 앱이 실행 중인 동안 한 번 알려줍니다. 지난 시점의 알림을 소급해 보내지 않습니다.

앱과 CLI는 Swift 코어를 공유합니다. 관리 연결에는 별도 tmux 서버를 사용하며, 종료 전 해당 터미널과 OpenConnect 프로세스의 상위 프로세스 관계를 확인합니다. 상태 변경 기록은 사용자 전용 폴더 `~/Library/Application Support/KVPNBar`에 시각과 상태 이름만 최대 200건 저장합니다. 기록은 앱이나 연결 관리 명령이 관찰한 시점에만 남습니다.

## 개발용 빌드

```sh
swift test
./scripts/build.sh
./bin/kvpn-bar status
```

Homebrew를 통하지 않고 직접 빌드해 연결하려면 원본 프로그램을 기본 경로인 `~/.local/share/kaist-openconnect/kvpn`에 설치하고 OpenConnect와 tmux를 준비하세요. 개발용 `./scripts/install.sh`는 사용자 응용 프로그램 폴더에 설치하며, 이미 Homebrew로 설치된 `kvpn-bar`는 덮어쓰지 않습니다.

## 출처

Homebrew 설치에는 [predict-woo/kaist-openconnect](https://github.com/predict-woo/kaist-openconnect/tree/a793433d92cc021478faf72010adbd7285e27744)의 인증 클라이언트가 포함됩니다. 원본은 MIT 라이선스이며 저작권 표기와 라이선스 전문은 앱 내부 `Contents/Resources/kaist-openconnect/LICENSE`에 있습니다. [OpenConnect](https://www.infradead.org/openconnect/)와 [tmux](https://github.com/tmux/tmux)는 Homebrew 의존성으로 설치됩니다.
