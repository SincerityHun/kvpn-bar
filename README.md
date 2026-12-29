# KVPN Bar

macOS 메뉴바에서 KAIST VPN 연결 상태와 예상 만료 시각을 확인하고, 다시 연결하거나 연결을 종료할 수 있습니다. [kaist-openconnect](https://github.com/predict-woo/kaist-openconnect)를 사용하는 비공식 앱이며 터미널 명령도 제공합니다.

## Homebrew로 설치

```sh
brew install sincerityhun/tap/kvpn-bar
```

처음 설치할 때 Homebrew가 신뢰 여부를 물으면 패키지 이름이 `sincerityhun/tap/kvpn-bar`인지 확인하고 진행하세요.

macOS 13 이상, [Homebrew](https://brew.sh/), Swift 5.9 이상을 지원하는 Xcode 또는 Command Line Tools가 필요합니다. Homebrew가 OpenConnect, tmux, Python과 인증 클라이언트를 설치하고 Mac에서 앱을 빌드합니다. 기존 `kvpn` 명령과 저장된 설정은 그대로 유지됩니다.

## 처음 연결하기

1. 터미널에서 `kvpn-bar menu`를 실행해 상태 창을 엽니다.
2. **KAIST VPN 연결**을 누르고 터미널 안내에 따라 로그인과 2차 인증을 마칩니다.
3. 메뉴바의 방패 아이콘을 눌러 연결 상태를 확인합니다. 만료 30분 전 알림은 톱니바퀴를 눌러 켤 수 있습니다.

![KVPN Bar 연결 화면의 실행 시간, 송수신량, 예상 만료 시각과 설정 화면의 알림 옵션](docs/kvpn-bar.png)

*예시 데이터로 표시한 연결 상태(왼쪽)와 설정(오른쪽)입니다. 예상 만료 시각은 접속 시간 설정을 기준으로 계산합니다.*

## 메뉴바에서 연결 관리하기

방패 아이콘이 보이지 않으면 터미널에서 `kvpn-bar menu`를 실행하세요. 앱이 이미 실행 중일 때 Finder에서 앱을 다시 열어도 별도 상태 창이 표시됩니다. 노치가 있는 화면에서는 오른쪽에 배치하고, 공간이 부족하면 시간 표시를 자동으로 줄입니다.

방패 아이콘을 누르면 클릭한 화면의 메뉴바 아래에 상태 창이 열립니다. 방패를 다시 누르거나 Esc를 누르면 닫힙니다. 여기에서 연결 상태, OpenConnect 실행 시간, 인터페이스와 누적 수신·송신량을 확인할 수 있습니다. 눈 모양 버튼으로 가려진 VPN 주소를 표시합니다. 메뉴바에는 실행 시간이 시·분 단위로, 상태 창에는 초 단위까지 표시됩니다.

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

## 업데이트 및 삭제

- 업데이트 전 메뉴바에서 앱을 종료한 후 `brew update`, `brew upgrade sincerityhun/tap/kvpn-bar`, `kvpn-bar menu`를 순서대로 실행하세요.
- 삭제하려면 관리 중인 연결을 종료하고 로그인 시 자동 실행을 끈 후 앱을 종료하고 `brew uninstall kvpn-bar`를 실행하세요. 상태 기록과 원본 로그인 정보는 유지됩니다.
- 0.2.x 로컬 설치가 있다면 기존 소스 폴더에서 `./scripts/install.sh --restore`로 원래 명령을 복원할 수 있습니다. 이전 앱을 종료한 뒤 새 앱을 실행하세요.

## 개발용 빌드

```sh
swift test
./scripts/build.sh
./bin/kvpn-bar status
```

Homebrew를 통하지 않고 직접 빌드해 연결하려면 원본 프로그램을 기본 경로인 `~/.local/share/kaist-openconnect/kvpn`에 설치하고 OpenConnect와 tmux를 준비하세요. 개발용 `./scripts/install.sh`는 사용자 응용 프로그램 폴더에 설치하며, 이미 Homebrew로 설치된 `kvpn-bar`는 덮어쓰지 않습니다.

## 출처

Homebrew 설치에는 [predict-woo/kaist-openconnect](https://github.com/predict-woo/kaist-openconnect/tree/a793433d92cc021478faf72010adbd7285e27744)의 인증 클라이언트가 포함됩니다. 원본은 MIT 라이선스이며 저작권 표기와 라이선스 전문은 앱 내부 `Contents/Resources/kaist-openconnect/LICENSE`에 있습니다. [OpenConnect](https://www.infradead.org/openconnect/)와 [tmux](https://github.com/tmux/tmux)는 Homebrew 의존성으로 설치됩니다.
