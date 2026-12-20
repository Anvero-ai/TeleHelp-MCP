# 직접 설정하기

설치 스크립트를 쓰지 않을 때의 방법입니다. 상담원 프로그램의 **AI 상담** 창에서 **[연결 방법]** 을 누르면 연결 프로그램이 아래 자리에 놓이고, 이 PC 의 경로가 든 설정 글이 복사됩니다.

```
%LOCALAPPDATA%\THelp\mcp\THelpBridge.exe --mcp
```

이 자리는 TeleHelp 를 업데이트해도 바뀌지 않습니다. `%LOCALAPPDATA%\THelp\bridge\…` 안의 파일은 업데이트 때 지워지므로 등록하지 마세요.

아래의 `사용자` 는 자기 Windows 사용자 폴더 이름으로 바꿉니다. 설정한 뒤에는 AI 프로그램을 껐다 켭니다.

## Codex

`%USERPROFILE%\.codex\config.toml` 끝에 더합니다([예시 파일](../examples/codex-config.toml)).

```toml
[mcp_servers.TeleHelp]
command = 'C:\Users\사용자\AppData\Local\THelp\mcp\THelpBridge.exe'
args = ["--mcp"]
tool_timeout_sec = 200
```

`tool_timeout_sec` 는 꼭 넣으세요. 명령 하나가 150초까지 걸릴 수 있습니다.

## Claude Code

PowerShell 에서 한 번 실행합니다.

```powershell
claude mcp add --scope user TeleHelp -- "$env:LOCALAPPDATA\THelp\mcp\THelpBridge.exe" --mcp
```

`/mcp` 에서 `TeleHelp` 가 보이면 됩니다.

## 그 밖의 MCP 프로그램(요청 시)

공식 지원은 Codex · Claude Code 둘입니다. 다른 프로그램은 [문의](https://telehelp.net/contact)하시면 연결을 도와드립니다. 아래는 그때 쓰는 설정입니다.

| 프로그램 | 설정 파일 |
|---|---|
| Claude 데스크톱 | `%APPDATA%\Claude\claude_desktop_config.json` |
| Cursor | `%USERPROFILE%\.cursor\mcp.json` |

이미 있는 파일이면 `mcpServers` 안에 `TeleHelp` 항목만 더합니다([예시 파일](../examples/mcp-servers.json)).

```json
{
  "mcpServers": {
    "TeleHelp": {
      "command": "C:\\Users\\사용자\\AppData\\Local\\THelp\\mcp\\THelpBridge.exe",
      "args": ["--mcp"]
    }
  }
}
```

표준 입출력(stdio) MCP 를 지원하는 다른 AI 프로그램도 같은 `command` 와 `args` 로 등록하면 됩니다.

## 실행 전에 묻게 하기

TeleHelp 는 AI 가 부른 조치를 바로 실행합니다. 실행 전에 확인하고 싶으면 AI 프로그램 쪽에서 막습니다.

**Codex** — 읽기가 아닌 도구를 부를 때마다 묻습니다. `[mcp_servers.TeleHelp]` 묶음에 한 줄을 더합니다.

```toml
default_tools_approval_mode = "writes"
```

**Claude Code** — 허용하지 않은 도구는 처음 부를 때 묻습니다. "다시 묻지 않기"를 고르지 않으면 계속 묻습니다.

## 제거

- Codex(그리고 직접 넣은 다른 프로그램): 설정에서 `TeleHelp` 항목을 지웁니다.
- Claude Code: `claude mcp remove --scope user TeleHelp`
- 연결 프로그램: `%LOCALAPPDATA%\THelp\mcp` 폴더를 지웁니다. 상담원 프로그램에는 영향이 없습니다.
