# 설치 스크립트 시험. 사용자 폴더를 모두 임시 폴더로 바꿔 돌리므로 이 PC 의 진짜 설정은 건드리지 않는다.
#   powershell -ExecutionPolicy Bypass -File tests\run.ps1      (인터넷 필요: 공식 배포본 받기)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$box = Join-Path ([IO.Path]::GetTempPath()) ('telehelp-mcp-test-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$keep = @{}; foreach ($n in 'USERPROFILE', 'APPDATA', 'LOCALAPPDATA', 'CODEX_HOME', 'CLAUDE_CONFIG_DIR') { $keep[$n] = [Environment]::GetEnvironmentVariable($n) }
$script:bad = 0
function Check([string]$what, [bool]$ok) { if (-not $ok) { $script:bad++ }; Write-Host ('{0}  {1}' -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $what) -ForegroundColor $(if ($ok) { 'Green' } else { 'Red' }) }
function Write-Config([string]$path, [string]$text) { New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path) | Out-Null; [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false)) }
function Read-Config([string]$path) { [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8) }
function Get-BackupCount { @(Get-ChildItem $box -Recurse -Filter '*.bak-*').Count }
try {
    $env:USERPROFILE = "$box\홍 길동"; $env:APPDATA = "$env:USERPROFILE\AppData\Roaming"; $env:LOCALAPPDATA = "$env:USERPROFILE\AppData\Local"
    $env:CODEX_HOME = ''; $env:CLAUDE_CONFIG_DIR = "$env:USERPROFILE\claude"
    $relay = "$env:LOCALAPPDATA\THelp\mcp\THelpBridge.exe"
    $codex = "$env:USERPROFILE\.codex\config.toml"; $cursor = "$env:USERPROFILE\.cursor\mcp.json"; $desktop = "$env:APPDATA\Claude\claude_desktop_config.json"
    New-Item -ItemType Directory -Force $env:CLAUDE_CONFIG_DIR, $env:LOCALAPPDATA | Out-Null
    $toml = "model = `"x`"`n# 설명`n[mcp_servers.other]`ncommand = `"node`"`n`n[mcp_servers.thelp]`ncommand = 'C:\old\THelpBridge.exe'`nargs = [`"--mcp`"]`n`n[mcp_servers.thelp.env]`nA = `"1`"`n`n[profiles.a]`nmodel = `"y`"`n"
    Write-Config $codex $toml
    $json = '{"theme":"어두움","mcpServers":{"other":{"command":"node","args":["a"]}}}'
    Write-Config $cursor $json; Write-Config $desktop ''

    & "$repo\install.ps1" -DryRun -Client codex, cursor, claude-desktop
    Check '미리 보기는 아무것도 바꾸지 않는다' ((Read-Config $codex) -ceq $toml -and (Read-Config $cursor) -ceq $json -and -not (Test-Path $relay) -and (Get-BackupCount) -eq 0)

    & "$repo\install.ps1" -Client 'codex,cursor', 'claude-desktop'
    Check '공식 배포본을 받아 늘 같은 자리에 둔다(서명 정상)' ((Test-Path $relay) -and (Get-AuthenticodeSignature $relay).Status -eq 'Valid')
    $t = Read-Config $codex
    Check 'Codex: 옛 이름 · 옛 경로를 바꾸고 묶음은 하나' ($t.Contains("command = '$relay'") -and -not $t.Contains('C:\old') -and ($t -split "`n" | Where-Object { $_.StartsWith('[mcp_servers.TeleHelp]') } | Measure-Object).Count -eq 1 -and -not $t.Contains('mcp_servers.thelp'))
    Check 'Codex: 다른 줄은 그대로' ($t.StartsWith("model = `"x`"`n# 설명`n[mcp_servers.other]`ncommand = `"node`"`n`n[mcp_servers.TeleHelp]`n") -and $t.EndsWith("[mcp_servers.TeleHelp.env]`nA = `"1`"`n`n[profiles.a]`nmodel = `"y`"`n"))
    $c = Read-Config $cursor | ConvertFrom-Json
    Check 'Cursor: TeleHelp 만 더한다' ($c.theme -eq '어두움' -and $c.mcpServers.other.command -eq 'node' -and @($c.mcpServers.other.args).Count -eq 1 -and $c.mcpServers.TeleHelp.command -eq $relay -and $c.mcpServers.TeleHelp.args[0] -eq '--mcp')
    Check 'Claude 데스크톱: 빈 파일에도 넣는다' ((Read-Config $desktop | ConvertFrom-Json).mcpServers.TeleHelp.command -eq $relay)
    Check '고친 파일은 백업이 있다' ((Get-BackupCount) -eq 3)

    & "$repo\install.ps1" -Client codex, cursor, claude-desktop
    Check '두 번 돌려도 그대로' ((Read-Config $codex) -ceq $t -and (Get-BackupCount) -eq 3)

    # 옛 이름(thelp)으로 설치한 PC: 새 이름으로 옮기고, 둘 다 있으면 옛것만 지운다
    $both = "[mcp_servers.TeleHelp]`ncommand = '$relay'`nargs = [`"--mcp`"]`n`n[mcp_servers.thelp]`ncommand = '$relay'`n`n[mcp_servers.thelp.env]`nA = `"1`"`n`n[profiles.a]`nmodel = `"y`"`n"
    Write-Config $codex $both
    Write-Config $cursor (@{ mcpServers = @{ thelp = @{ command = 'C:\old\THelpBridge.exe'; args = @('--mcp'); env = @{ A = '1' } }; other = @{ command = 'node' } } } | ConvertTo-Json -Depth 9)
    $was = Read-Config $cursor
    & "$repo\install.ps1" -Check -Client codex, cursor
    Check '옛 이름: 상태 보기는 바꾸지 않는다' ((Read-Config $codex) -ceq $both -and (Read-Config $cursor) -ceq $was)
    & "$repo\install.ps1" -Client codex, cursor
    $t = Read-Config $codex
    Check '옛 이름: Codex 에 둘 다 있으면 옛것만 지운다' ($t -ceq "[mcp_servers.TeleHelp]`ncommand = '$relay'`nargs = [`"--mcp`"]`n`n[profiles.a]`nmodel = `"y`"`n")
    $c = (Read-Config $cursor | ConvertFrom-Json).mcpServers
    Check '옛 이름: Cursor 항목을 옮기고 더해 둔 설정은 남긴다' (-not $c.PSObject.Properties['thelp'] -and $c.TeleHelp.command -eq $relay -and $c.TeleHelp.env.A -eq '1' -and $c.other.command -eq 'node')
    Write-Config $codex ($toml.Replace('C:\old\THelpBridge.exe', $relay)); & "$repo\install.ps1" -Client codex; $t = Read-Config $codex
    Check '옛 이름: Codex 머리줄의 이름만 바뀐다' ($t -ceq $toml.Replace('C:\old\THelpBridge.exe', $relay).Replace('mcp_servers.thelp', 'mcp_servers.TeleHelp'))

    if (Get-Command claude -CommandType Application -ErrorAction SilentlyContinue) {
        $f = "$env:CLAUDE_CONFIG_DIR\.claude.json"
        $null = claude mcp add --scope user thelp $relay
        & "$repo\install.ps1" -Client claude-code
        $c = (Read-Config $f | ConvertFrom-Json).mcpServers
        Check 'Claude Code: 사용자 범위로 등록하고 옛 이름은 지운다' ($c.TeleHelp.command -eq $relay -and $c.TeleHelp.args[0] -eq '--mcp' -and -not $c.PSObject.Properties['thelp'])
    } else { Write-Host 'SKIP  Claude Code 명령이 없다' }

    # 쓰는 중인 연결 프로그램도 바꿔 넣는다: 뒤에 8바이트를 붙인 '옛 판' 을 띄워 둔다
    $bridge = "$env:LOCALAPPDATA\THelp\bridge\AAAA"; New-Item -ItemType Directory -Force $bridge | Out-Null
    Copy-Item $relay "$bridge\THelpBridge.exe"
    $s = New-Object IO.FileStream $relay, 'Append'; $s.Write((New-Object byte[] 8), 0, 8); $s.Dispose()
    $i = New-Object Diagnostics.ProcessStartInfo $relay, '--mcp'; $i.UseShellExecute = $false; $i.RedirectStandardInput = $true; $i.RedirectStandardOutput = $true; $i.CreateNoWindow = $true
    $p = [Diagnostics.Process]::Start($i); Start-Sleep -Milliseconds 500
    $alive = -not $p.HasExited
    & "$repo\install.ps1" -Client codex
    Check '돌고 있는 옛 것을 비키고 새것을 둔다' ($alive -and -not $p.HasExited -and (Get-FileHash $relay).Hash -eq (Get-FileHash "$bridge\THelpBridge.exe").Hash)
    $p.Kill(); $p.WaitForExit()

    # 한 바이트라도 바뀐 파일은 쓰지 않는다(설치된 것이 그것뿐이면 공식 배포본을 받는다)
    $b = [IO.File]::ReadAllBytes($relay); $b[5000] = $b[5000] -bxor 1; [IO.File]::WriteAllBytes("$bridge\THelpBridge.exe", $b)
    & "$repo\install.ps1" -Client codex
    Check '고쳐진 파일은 쓰지 않는다' ((Get-AuthenticodeSignature $relay).Status -eq 'Valid')

    # 자동(고르지 않음): 공식 지원인 Codex · Claude Code 만 본다 — Claude 데스크톱 · Cursor 설정은 있어도 건드리지 않고, 지울 때는 지운다
    $dj = '{"mcpServers":{"TeleHelp":{"command":"C:\\old\\THelpBridge.exe","args":["--mcp"]}}}'
    Write-Config $desktop $dj; Write-Config $cursor $json
    & "$repo\install.ps1"
    Check '자동: Claude 데스크톱 · Cursor 는 건드리지 않는다' ((Read-Config $desktop) -ceq $dj -and (Read-Config $cursor) -ceq $json -and (Read-Config $codex).Contains("command = '$relay'"))

    $broken = '{ "mcpServers": { // 주석'
    Write-Config $cursor $broken
    $threw = $false; try { & "$repo\install.ps1" -Client cursor } catch { $threw = $true }
    Check '읽지 못하는 설정은 건드리지 않고 실패로 끝난다' ($threw -and (Read-Config $cursor) -ceq $broken)
    Write-Config $cursor $json

    & "$repo\install.ps1" -Uninstall
    $t = Read-Config $codex
    Check '제거: 설정에서 TeleHelp 만 지운다(자동 지우기는 Claude 데스크톱 · Cursor 도)' ($t -notmatch 'telehelp|thelp' -and $t.Contains('[mcp_servers.other]') -and $t.Contains('[profiles.a]') -and (Read-Config $desktop) -notmatch 'telehelp|thelp' -and (Read-Config $cursor) -notmatch 'telehelp|thelp')
    Check '제거: 연결 프로그램을 지운다' (-not (Test-Path $relay))
} finally {
    foreach ($n in $keep.Keys) { [Environment]::SetEnvironmentVariable($n, $keep[$n]) }
    if ($box -like '*\telehelp-mcp-test-*') { Remove-Item -LiteralPath $box -Recurse -Force -ErrorAction SilentlyContinue }
}
Write-Host ''
if ($script:bad) { throw "$($script:bad) 개 실패" }
Write-Host '모두 통과' -ForegroundColor Green
