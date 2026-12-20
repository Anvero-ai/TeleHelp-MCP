# TeleHelp MCP

쓰던 AI(Codex · Claude Code)가 **TeleHelp 로 연결된 고객 PC** 를 보고, 진단하고, 고치게 합니다.
다른 MCP 프로그램(Claude 데스크톱 · Cursor 등)은 [문의](https://telehelp.net/contact)하시면 연결을 도와드립니다.

```
AI 프로그램  →  이 PC 에서 실행 중인 TeleHelp 상담원 프로그램  →  고객 PC
```

이미 연결된 원격 지원 상담을 AI 가 함께 쓰는 방식입니다. 따로 서버를 열거나 Node.js · Python 을 설치하지 않습니다.

## 설치

Windows PowerShell 을 열고(관리자 권한 없이) 한 줄을 붙여 넣습니다.

```powershell
irm https://raw.githubusercontent.com/Anvero-ai/TeleHelp-MCP/main/install.ps1 | iex
```

이 PC 에 있는 AI 프로그램을 찾아 등록하고, 연결이 되는지까지 확인합니다. 끝나면 **AI 프로그램을 껐다 켜세요.**

내려받아 설치하려면 초록색 **Code → Download ZIP** 으로 받아 압축을 풀고 `install.cmd` 를 두 번 누릅니다.

### 먼저 있어야 하는 것

| | |
|---|---|
| Windows 10 · 11 | 상담원이 쓰는 PC |
| TeleHelp 상담원 프로그램 | [내려받기](https://telehelp.net/download/THelpAgent.exe) 후 로그인. 1.0.0.35 이상이어야 합니다 |
| 상담원 설정 | 회사 관리자가 관리 화면 › 계정에서 그 상담원의 **외부 AI 사용**을 켭니다(처음에는 꺼져 있고, 관리자 자신도 켜야 합니다) |
| 회사 설정 | 관리 화면 › AI 상담에서 **외부 AI 연결 허용**. AI 에게 명령 · 설치까지 맡기려면 **명령 실행 허용**도 켭니다(둘 다 처음에는 꺼져 있습니다) |
| AI 프로그램 | Codex · Claude Code 가운데 하나 이상 |

## 쓰는 법

1. TeleHelp 상담원 프로그램으로 평소처럼 고객과 연결합니다.
2. AI 에게 말합니다: **"TeleHelp 연결 확인해줘"**
3. 시킬 일을 말합니다.

```
고객 PC 가 왜 느린지 확인하고 원인을 정리해줘.
화면에 뜬 오류 창을 보고 무슨 뜻인지, 어떻게 고치는지 알려줘.
프린터 드라이버를 설치하고 끝날 때까지 기다렸다가 시험 인쇄가 되는지 봐줘.
바탕화면의 안내문.pdf 를 고객 바탕화면에 보내줘.
진단만 해줘. PC 를 바꾸는 일은 하기 전에 나한테 먼저 물어봐.
```

## 할 수 있는 일 (도구 30개)

| 하는 일 | 도구 |
|---|---|
| 상담 찾기 · 연결 점검 | `telehelp_sessions` `telehelp_details` `telehelp_self_test` `telehelp_catalog` |
| 진단 | `telehelp_read` `telehelp_processes` `telehelp_sound_check` |
| 화면 보기 · 글 읽기 | `telehelp_screenshot` `telehelp_screen_read` `telehelp_monitor_select` |
| 마우스 · 키보드 | `telehelp_input_state` `telehelp_mouse_input` `telehelp_key_input` |
| 명령 · 설치 · 기다리기 | `telehelp_shell` `telehelp_run` `telehelp_wait` `telehelp_process_kill` |
| 정해진 조치 | `telehelp_propose` `telehelp_proposal` |
| 파일 · 클립보드 | `telehelp_file_list` `telehelp_file_read` `telehelp_file_send` `telehelp_file_get` `telehelp_transfers` `telehelp_clipboard_set` `telehelp_clipboard_get` |
| 고객과 채팅 · 보고서 | `telehelp_chat` `telehelp_note` |
| 복원 지점 · 다시 시작 | `telehelp_restore_point` `telehelp_restart` |

도구마다 하는 일은 [docs/tools.md](docs/tools.md) 에 있습니다.

## 꼭 알아 둘 것

- **AI 가 고객 PC 에 접근한 내용은 보고서로 항상 남습니다.** 끄거나 지울 수 없고, 기록하지 못하면 도구가 실행되지 않습니다. 회사 관리자가 관리 화면의 상담 내역에서 봅니다. 무엇을 했는지(명령 · 경로 등)만 남기고 읽은 값과 입력한 글자는 남기지 않습니다.
- **AI 가 부른 조치와 명령은 상담원에게 다시 묻지 않고 바로 실행됩니다.** 먼저 묻게 하려면 부탁할 때 "바꾸기 전에 물어봐"라고 쓰거나, AI 프로그램의 도구 승인 설정을 켜세요([방법](docs/manual-setup.md#실행-전에-묻게-하기)).
- **읽은 내용과 화면은 그 AI 를 만든 회사로 전달됩니다.** 계정 · PC 이름 · 메일 · IP 는 글에서 가리지만 화면 그림은 가리지 않습니다. 개인정보가 보이는 창은 먼저 닫으세요.
- 고객 화면에는 AI 가 한 일이 표시되고, 고객이 **제어 중지**를 누르면 조치 · 명령 · 입력이 막힙니다.
- PC 다시 시작은 고객이 허용해야 하고, 파일은 고객이 파일 전송을 허용해야 합니다.

## 상태 보기 · 업데이트 · 제거

| | 내려받은 폴더에서 |
|---|---|
| 상태만 보기 | `.\install.cmd -Check` |
| 무엇이 바뀌는지 미리 보기 | `.\install.cmd -DryRun` |
| 고른 프로그램에만 등록 | `.\install.cmd -Client codex,claude-code` |
| 제거 | `.\install.cmd -Uninstall` |

한 줄 설치로도 옵션을 줄 수 있습니다.

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Anvero-ai/TeleHelp-MCP/main/install.ps1))) -Uninstall
```

업데이트는 따로 할 일이 없습니다. TeleHelp 상담원 프로그램이 업데이트되면 연결 프로그램도 같이 맞춰집니다.

## 안 될 때

| 보이는 것 | 할 일 |
|---|---|
| AI 에 `telehelp_…` 도구가 없다 | AI 프로그램을 완전히 껐다 켭니다. 그래도 없으면 `install.cmd -Check` |
| "열린 상담이 없습니다" | 상담원 프로그램으로 고객과 연결합니다. 이미 연결했다면 회사 관리자에게 **외부 AI 연결 허용**과 내 계정의 **외부 AI 사용**이 켜져 있는지 확인합니다 |
| 연결했는데도 상담을 못 찾는다 | AI 프로그램을 상담원 프로그램과 **같은 Windows 사용자**로, 관리자 권한 없이 켭니다 |
| "접근 기록을 남기지 못해 실행하지 않았습니다" | 인터넷 연결을 확인하고 다시 시킵니다. 고객 PC 에는 아무 일도 하지 않았습니다 |
| 명령 · 설치만 거절된다 | 회사 설정의 **명령 실행 허용**과 상담원별 권한을 확인합니다 |
| "새 고객 프로그램이 필요합니다" | 고객이 접속 페이지에서 프로그램을 새로 받아 다시 연결합니다 |

## 설치 스크립트가 하는 일

1. 연결 프로그램 `THelpBridge.exe` 를 `%LOCALAPPDATA%\THelp\mcp` 에 둡니다. 설치된 상담원 프로그램의 것을 쓰고, 없으면 `telehelp.net` 의 공식 배포본을 받아 SHA-256 을 확인합니다. 어느 쪽이든 **Tsoft 코드 서명이 맞아야** 씁니다.
2. AI 프로그램 설정에 `TeleHelp` 항목만 더합니다. Codex 의 설정 파일은 고치기 전에 `.bak-날짜` 로 백업하고, Claude Code 는 공식 명령 `claude mcp add` 로 등록합니다. 예전에 `thelp` 로 등록한 PC 에서 다시 실행하면 이름만 `TeleHelp` 로 바뀝니다.
3. 연결 프로그램을 한 번 띄워 응답을 확인합니다.

관리자 권한을 요구하지 않고, 서비스 · 예약 작업 · 열린 포트를 만들지 않으며, 계정이나 토큰을 읽지 않습니다. 코드는 [src/setup.ps1](src/setup.ps1) 하나입니다.

직접 설정하려면 [docs/manual-setup.md](docs/manual-setup.md) 를 보세요.

---

**English** — TeleHelp MCP lets Codex or Claude Code (officially supported; ask us about other MCP clients) work on the customer PC you are already supporting through the TeleHelp agent app (Windows). Run the one-line installer above in PowerShell, restart your AI app, connect to a customer in TeleHelp, then ask the AI to "check the TeleHelp connection". A company admin must turn on external AI for each agent. Everything the AI does on the customer PC is always recorded in an access report that cannot be turned off. Actions requested by the AI run without another confirmation, and what it reads is sent to your AI provider.
