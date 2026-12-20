# TeleHelp MCP 설치: 이 PC 의 AI 프로그램(Codex · Claude Code)에 TeleHelp 상담원 프로그램을 등록한다.
# 공식 지원은 Codex · Claude Code 둘이다(2026-12-20). Claude 데스크톱 · Cursor 는 -Client 로 고를 때만 등록한다(요청한 회사를 도울 때).
#
#   AI 프로그램 -> THelpBridge.exe --mcp (이 스크립트가 등록하는 것) -> 실행 중인 TeleHelp 상담원 프로그램 -> 고객 PC
#
# 하는 일
#   1. 연결 프로그램(THelpBridge.exe)을 늘 같은 자리(%LOCALAPPDATA%\THelp\mcp)에 둔다.
#      설치된 상담원 프로그램의 것을 쓰고, 없으면 telehelp.net 의 공식 배포본을 받는다. 어느 쪽이든 Tsoft 서명을 확인한다.
#   2. 찾은 AI 프로그램의 설정에 "TeleHelp" 항목만 더한다. 옛 이름("thelp") 항목은 새 이름으로 옮긴다. 고치기 전에 설정 파일을 백업한다.
#   3. 연결 프로그램을 한 번 띄워 도구 목록이 나오는지 본다.
# 하지 않는 일: 관리자 권한 요청, 서비스 · 예약 작업 만들기, 포트 열기, 계정 정보 읽기.
#
# 보통은 저장소 맨 위의 install.ps1 이 이 파일을 부른다. Windows PowerShell 5.1 과 PowerShell 7 에서 돈다.
[CmdletBinding()]
param(
    [string[]]$Client = @('auto'),   # auto(= codex · claude-code 가운데 있는 것) · codex · claude-code · claude-desktop · cursor (쉼표로 여럿)
    [switch]$Uninstall,              # 등록과 연결 프로그램을 지운다
    [switch]$Check,                  # 아무것도 바꾸지 않고 상태만 본다
    [switch]$DryRun                  # 무엇을 바꿀지만 보여 준다
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$Name = 'TeleHelp'
$OldName = 'thelp'                   # 2026-12-18 전에 쓰던 등록 이름
$Site = 'https://telehelp.net'
$MinVersion = [version]'1.0.0.21'    # 이 판부터 [허용] 없이 자동으로 연결된다
$AllClients = @('codex', 'claude-code', 'claude-desktop', 'cursor')
$Supported = @('codex', 'claude-code')   # 공식 지원 — auto 는 이것만 찾는다(지우기는 예전에 넣은 것까지 넷 다 본다)
$Titles = @{ 'codex' = 'Codex'; 'claude-code' = 'Claude Code'; 'claude-desktop' = 'Claude 데스크톱'; 'cursor' = 'Cursor' }

$AppDir = Join-Path $env:LOCALAPPDATA 'THelp'
$RelayDir = Join-Path $AppDir 'mcp'
$Relay = Join-Path $RelayDir 'THelpBridge.exe'
$AgentExe = Join-Path $env:LOCALAPPDATA 'Programs\THelp Agent\THelpAgent.exe'
$Utf8 = New-Object System.Text.UTF8Encoding $false

function Say([string]$mark, [string]$text) {
    $color = switch ($mark) { 'OK' { 'Green' } '!!' { 'Yellow' } 'XX' { 'Red' } default { 'Gray' } }
    Write-Host ('  [{0}] ' -f $mark) -ForegroundColor $color -NoNewline
    Write-Host $text
}

# ---- 연결 프로그램 ----

function Test-TsoftSigned([string]$path) {
    $s = Get-AuthenticodeSignature -LiteralPath $path
    return $s.Status -eq 'Valid' -and $s.SignerCertificate.Subject -match '^CN="?Tsoft Co\.'
}

function Get-FileVer([string]$path) {
    $i = (Get-Item -LiteralPath $path).VersionInfo
    return New-Object version $i.FileMajorPart, $i.FileMinorPart, $i.FileBuildPart, $i.FilePrivatePart
}

function Find-InstalledRelay {
    $root = Join-Path $AppDir 'bridge'
    if (-not (Test-Path -LiteralPath $root)) { return $null }
    $best = $null
    foreach ($f in Get-ChildItem -LiteralPath $root -Directory | ForEach-Object { Join-Path $_.FullName 'THelpBridge.exe' }) {
        if (-not (Test-Path -LiteralPath $f)) { continue }
        $v = Get-FileVer $f
        if ($v -lt $MinVersion -or ($best -and $v -le $best.Version)) { continue }
        if (Test-TsoftSigned $f) { $best = [pscustomobject]@{ Path = $f; Version = $v } }
    }
    return $best
}

function Get-OfficialRelay {
    # 공식 배포 목록의 bridge 항목: 주소 · SHA-256 이 들어 있다
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $list = Invoke-RestMethod -UseBasicParsing -Uri "$Site/download/channel/stable.json"
    $item = $list.bridge
    if ($item.path -notmatch '^/download/bridge/THelpBridge-[0-9A-F]{16}\.exe$' -or $item.sha256 -notmatch '^[0-9A-Fa-f]{64}$') { throw '배포 목록의 모양이 예상과 다릅니다.' }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('THelpBridge-{0}.exe' -f [guid]::NewGuid().ToString('N'))
    Invoke-WebRequest -UseBasicParsing -Uri "$Site$($item.path)" -OutFile $tmp
    if ((Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne $item.sha256 -or -not (Test-TsoftSigned $tmp)) {
        Remove-Item -LiteralPath $tmp -Force
        throw '받은 파일의 해시 또는 Tsoft 서명이 맞지 않아 지웠습니다.'
    }
    return [pscustomobject]@{ Path = $tmp; Version = [version]$item.version }
}

function Install-Relay {
    $src = Find-InstalledRelay
    $temp = $null
    try {
        if (-not $src) {
            if ($DryRun) { Say '--' "연결 프로그램을 $Site 에서 받아 $Relay 에 둡니다."; return }
            $src = Get-OfficialRelay
            $temp = $src.Path
        }
        $same = (Test-Path -LiteralPath $Relay) -and (Get-FileHash -LiteralPath $Relay).Hash -eq (Get-FileHash -LiteralPath $src.Path).Hash
        if ($same) { Say 'OK' "연결 프로그램 $($src.Version) (이미 최신)"; return }
        if ($DryRun) { Say '--' "연결 프로그램 $($src.Version) 을 $Relay 에 둡니다."; return }
        New-Item -ItemType Directory -Force -Path $RelayDir | Out-Null
        # AI 프로그램이 띄워 둔 옛 것은 덮어쓸 수 없지만 이름은 바꿀 수 있다(상담원 프로그램과 같은 규칙 · 같은 이름)
        Get-ChildItem -LiteralPath $RelayDir -Filter 'THelpBridge.old-*.exe' | Remove-Item -Force -ErrorAction SilentlyContinue
        $new = Join-Path $RelayDir 'THelpBridge.new.exe'
        Copy-Item -LiteralPath $src.Path -Destination $new -Force
        if (Test-Path -LiteralPath $Relay) {
            $old = Join-Path $RelayDir ('THelpBridge.old-{0}-{1}.exe' -f [Environment]::TickCount, $PID)
            Move-Item -LiteralPath $Relay -Destination $old -Force
            try { Move-Item -LiteralPath $new -Destination $Relay -Force } catch { Move-Item -LiteralPath $old -Destination $Relay -Force; throw }
            Remove-Item -LiteralPath $old -Force -ErrorAction SilentlyContinue
        } else { Move-Item -LiteralPath $new -Destination $Relay -Force }
        Say 'OK' "연결 프로그램 $($src.Version) 설치 (Tsoft 서명 확인)"
    } finally {
        if ($temp) { Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue }
    }
}

# 연결 프로그램을 띄워 MCP 로 말을 걸어 본다: 도구 수와 연결 점검 결과
function Test-Relay {
    $i = New-Object Diagnostics.ProcessStartInfo
    $i.FileName = $Relay; $i.Arguments = '--mcp'; $i.UseShellExecute = $false; $i.CreateNoWindow = $true
    $i.RedirectStandardInput = $true; $i.RedirectStandardOutput = $true; $i.StandardOutputEncoding = $Utf8
    $p = [Diagnostics.Process]::Start($i)
    try {
        $ask = {
            param($json, [bool]$answer)
            $b = $Utf8.GetBytes($json + "`n")
            $p.StandardInput.BaseStream.Write($b, 0, $b.Length); $p.StandardInput.BaseStream.Flush()
            if (-not $answer) { return }
            $t = $p.StandardOutput.ReadLineAsync()
            if (-not $t.Wait(15000) -or -not $t.Result) { throw '연결 프로그램이 답하지 않습니다.' }
            return $t.Result | ConvertFrom-Json
        }
        $hello = & $ask '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"telehelp-mcp-setup","version":"1"}}}' $true
        & $ask '{"jsonrpc":"2.0","method":"notifications/initialized"}' $false
        $tools = & $ask '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}' $true
        $self = & $ask '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"thelp_self_test","arguments":{}}}' $true
        return [pscustomobject]@{
            Version = $hello.result.serverInfo.version
            Tools   = @($tools.result.tools).Count
            Verdict = $self.result.structuredContent.verdict
            Next    = $self.result.structuredContent.next
        }
    } finally {
        try { $p.StandardInput.Close() } catch {}
        if (-not $p.WaitForExit(3000)) { $p.Kill() }
        $p.Dispose()
    }
}

# ---- AI 프로그램 설정 ----

function Save-Text([string]$path, [string]$text) {
    $dir = Split-Path -Parent $path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    if (Test-Path -LiteralPath $path) {
        $backup = '{0}.bak-{1}' -f $path, (Get-Date -Format 'yyyyMMdd-HHmmss')
        Copy-Item -LiteralPath $path -Destination $backup -Force
        Say '--' "백업: $backup"
    }
    [IO.File]::WriteAllText($path, $text, $Utf8)
}

function Read-Text([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return '' }
    return [IO.File]::ReadAllText($path, $Utf8).TrimStart([char]0xFEFF)
}

function Get-CodexConfig { if ($env:CODEX_HOME) { Join-Path $env:CODEX_HOME 'config.toml' } else { Join-Path $env:USERPROFILE '.codex\config.toml' } }

function Get-ClaudeCli {
    # .ps1 로 된 명령은 '--' 를 삼키므로 exe · cmd 만 쓴다
    $c = Get-Command claude -CommandType Application -ErrorAction SilentlyContinue | Where-Object { $_.Source -match '\.(exe|cmd)$' } | Select-Object -First 1
    if ($c) { return $c.Source }
    $f = Join-Path $env:USERPROFILE '.local\bin\claude.exe'
    if (Test-Path -LiteralPath $f) { return $f }
    return $null
}

function Invoke-Claude([string[]]$arguments) {
    $ErrorActionPreference = 'Continue'   # 5.1 은 표준 오류 글을 예외로 만든다
    $out = & (Get-ClaudeCli) @arguments 2>&1 | ForEach-Object { "$_" }
    return [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($out -join "`n") }
}

function Get-JsonConfigs([string]$client) {
    if ($client -eq 'cursor') { return @(Join-Path $env:USERPROFILE '.cursor\mcp.json') }
    $found = @()
    $plain = Join-Path $env:APPDATA 'Claude'
    if (Test-Path -LiteralPath $plain) { $found += Join-Path $plain 'claude_desktop_config.json' }
    # Microsoft Store 형식으로 깔린 Claude 데스크톱은 자기 폴더의 설정을 읽는다
    $packages = Join-Path $env:LOCALAPPDATA 'Packages'
    if (Test-Path -LiteralPath $packages) {
        foreach ($d in Get-ChildItem -LiteralPath $packages -Directory -Filter 'Claude_*') {
            $r = Join-Path $d.FullName 'LocalCache\Roaming\Claude'
            if (Test-Path -LiteralPath $r) { $found += Join-Path $r 'claude_desktop_config.json' }
        }
    }
    if (-not $found.Count) { $found += Join-Path $plain 'claude_desktop_config.json' }
    return $found
}

function Test-Present([string]$client) {
    switch ($client) {
        'codex' { return (Test-Path -LiteralPath (Split-Path -Parent (Get-CodexConfig))) -or [bool](Get-Command codex -ErrorAction SilentlyContinue) }
        'claude-code' { return [bool](Get-ClaudeCli) }
        'claude-desktop' { return [bool](@(Get-JsonConfigs $client) | Where-Object { Test-Path -LiteralPath (Split-Path -Parent $_) }) }
        'cursor' { return Test-Path -LiteralPath (Join-Path $env:USERPROFILE '.cursor') }
    }
}

# Codex: [mcp_servers.이름] 묶음(다음 머리줄 앞까지)만 찾아 다룬다. 다른 줄은 그대로 둔다.
function Get-TomlPattern([string]$n, [string]$end) { '(?m)^[ \t]*\[mcp_servers\.(?:"' + $n + '"|' + $n + ')' + $end + '[^\r\n]*(?:\r?\n(?![ \t]*\[)[^\r\n]*)*(?:\r?\n)?' }
function Remove-TomlServer([string]$text, [string]$n) { [regex]::Replace([regex]::Replace($text, (Get-TomlPattern $n '\.'), ''), (Get-TomlPattern $n '\]'), '') }
$TomlBlock = Get-TomlPattern $Name '\]'

function Get-TomlPath { if ($Relay.Contains("'")) { '"' + $Relay.Replace('\', '\\') + '"' } else { "'$Relay'" } }

function Set-Codex([bool]$remove) {
    $path = Get-CodexConfig
    $text = Read-Text $path
    $nl = if ($text -and -not $text.Contains("`r`n")) { "`n" } else { "`r`n" }
    $old = [regex]::IsMatch($text, (Get-TomlPattern $OldName '\]'))
    if ($remove) {
        if (-not $old -and -not [regex]::IsMatch($text, $TomlBlock)) { return 'none' }
        if (-not $DryRun) { Save-Text $path (Remove-TomlServer (Remove-TomlServer $text $Name) $OldName) }
        return 'removed'
    }
    if ($old) {
        # 옛 이름: 새 이름이 이미 있으면 지우고, 없으면 머리줄의 이름만 바꾼다(더해 둔 설정은 남는다)
        if ([regex]::IsMatch($text, $TomlBlock)) { $text = Remove-TomlServer $text $OldName }
        else { $text = [regex]::Replace($text, ('(?m)^([ \t]*\[mcp_servers\.)(?:"' + $OldName + '"|' + $OldName + ')(?=[.\]])'), ('${1}' + $Name)) }
    }
    $has = [regex]::Match($text, $TomlBlock)
    if ($has.Success -and $has.Value.Contains((Get-TomlPath))) {
        if (-not $old) { return 'same' }
        if (-not $DryRun) { Save-Text $path $text }
        return 'renamed'
    }
    if ($text -match '(?m)^[ \t]*mcp_servers[ \t]*=') { throw "설정에 mcp_servers 가 한 줄로 적혀 있어 고치지 않았습니다. 직접 더해 주세요: $path" }
    $block = @("[mcp_servers.$Name]", "command = $(Get-TomlPath)", 'args = ["--mcp"]', 'tool_timeout_sec = 200', '') -join $nl
    if ($has.Success) { $text = $text.Remove($has.Index, $has.Length).Insert($has.Index, $block + $nl) }
    else { $text = $(if ($text.Trim()) { $text.TrimEnd() + $nl + $nl } else { '' }) + $block }
    if (-not $DryRun) { Save-Text $path $text }
    return $(if ($old) { 'renamed' } else { 'added' })
}

function Set-ClaudeCode([bool]$remove) {
    $now = Invoke-Claude @('mcp', 'get', $Name)
    $exists = $now.Code -eq 0
    $before = Invoke-Claude @('mcp', 'get', $OldName)
    $old = $before.Code -eq 0 -and $before.Text -match 'Scope:\s*User'
    if ($remove) {
        if (-not $exists -and -not $old) { return 'none' }
        if (-not $DryRun) {
            foreach ($n in @($(if ($exists) { $Name }), $(if ($old) { $OldName })) | Where-Object { $_ }) {
                $r = Invoke-Claude @('mcp', 'remove', '--scope', 'user', $n); if ($r.Code -ne 0) { throw $r.Text }
            }
        }
        return 'removed'
    }
    $done = if ($old) { 'renamed' } else { 'added' }
    $right = $exists -and $now.Text.Contains($Relay)
    if ($right -and -not $old) { return 'same' }
    if ($DryRun) { return $done }
    if (-not $right) {
        if ($exists) { $null = Invoke-Claude @('mcp', 'remove', '--scope', 'user', $Name) }
        $r = Invoke-Claude @('mcp', 'add', '--scope', 'user', $Name, '--', $Relay, '--mcp')
        if ($r.Code -ne 0) { throw $r.Text }
    }
    # 새 이름을 넣은 뒤에 옛 이름을 지운다(중간에 실패해도 연결은 남는다)
    if ($old) { $r = Invoke-Claude @('mcp', 'remove', '--scope', 'user', $OldName); if ($r.Code -ne 0) { throw $r.Text } }
    return $done
}

function Set-JsonConfig([string]$path, [bool]$remove) {
    $text = Read-Text $path
    if ($text.Trim()) {
        try { $root = $text | ConvertFrom-Json } catch { throw "설정 파일을 JSON 으로 읽지 못해 고치지 않았습니다: $path" }
        if ($root -isnot [pscustomobject]) { throw "설정 파일의 모양이 예상과 달라 고치지 않았습니다: $path" }
    } else { $root = [pscustomobject]@{} }
    $servers = if ($root.PSObject.Properties['mcpServers']) { $root.mcpServers } else { $null }
    $item = if ($servers -and $servers.PSObject.Properties[$Name]) { $servers.$Name } else { $null }
    $old = if ($servers -and $servers.PSObject.Properties[$OldName]) { $servers.$OldName } else { $null }
    if ($remove) {
        if (-not $item -and -not $old) { return 'none' }
        $servers.PSObject.Properties.Remove($Name)
        $servers.PSObject.Properties.Remove($OldName)
        if (-not $DryRun) { Save-Text $path ($root | ConvertTo-Json -Depth 100) }
        return 'removed'
    }
    if ($item -and $item.command -eq $Relay -and -not $old) { return 'same' }
    if ($old) {
        # 옛 이름으로 넣어 둔 항목을 새 이름으로 옮긴다(더해 둔 env 등은 남는다)
        $servers.PSObject.Properties.Remove($OldName)
        if (-not $item -and $old -is [pscustomobject]) { $item = $old }
    }
    if (-not $servers) {
        $servers = [pscustomobject]@{}
        $root | Add-Member -NotePropertyName mcpServers -NotePropertyValue $servers -Force
    }
    if ($old -and $item) {
        $item | Add-Member -NotePropertyName command -NotePropertyValue $Relay -Force
        $item | Add-Member -NotePropertyName args -NotePropertyValue @('--mcp') -Force
    } else { $item = [pscustomobject]@{ command = $Relay; args = @('--mcp') } }
    $servers | Add-Member -NotePropertyName $Name -NotePropertyValue $item -Force
    if (-not $DryRun) { Save-Text $path ($root | ConvertTo-Json -Depth 100) }
    return $(if ($old) { 'renamed' } else { 'added' })
}

function Set-Client([string]$client, [bool]$remove) {
    switch ($client) {
        'codex' { return Set-Codex $remove }
        'claude-code' { return Set-ClaudeCode $remove }
        default {
            $results = @(Get-JsonConfigs $client | ForEach-Object { Set-JsonConfig $_ $remove })
            foreach ($r in 'added', 'renamed', 'removed', 'same') { if ($results -contains $r) { return $r } }
            return 'none'
        }
    }
}

# ---- 차례대로 ----

if ($env:OS -ne 'Windows_NT') { throw 'TeleHelp 상담원 프로그램이 있는 Windows PC 에서 실행해 주세요.' }

$wanted = @($Client | ForEach-Object { $_ -split '[,\s]+' } | Where-Object { $_ } | ForEach-Object { $_.ToLowerInvariant() })
$auto = -not $wanted.Count -or $wanted -contains 'auto'
if (-not $auto) {
    $bad = @($wanted | Where-Object { $AllClients -notcontains $_ })
    if ($bad.Count) { throw "모르는 이름: $($bad -join ', ') (쓸 수 있는 것: $($AllClients -join ', '))" }
}
$pool = if ($auto -and -not $Uninstall) { $Supported } else { $AllClients }
$targets = @($pool | Where-Object { if ($auto) { Test-Present $_ } else { $wanted -contains $_ } })

Write-Host ''
Write-Host 'TeleHelp MCP' -ForegroundColor Red -NoNewline
Write-Host $(if ($Uninstall) { ' 제거' } elseif ($Check) { ' 상태' } elseif ($DryRun) { ' 미리 보기(바꾸지 않음)' } else { ' 설치' })
Write-Host ''

if ($Check) { $DryRun = $true }

if ($Uninstall) {
    foreach ($c in $targets) {
        try { Say 'OK' ('{0}: {1}' -f $Titles[$c], $(if ((Set-Client $c $true) -eq 'removed') { '등록을 지웠습니다' } else { '등록이 없습니다' })) }
        catch { Say 'XX' "$($Titles[$c]): $($_.Exception.Message)" }
    }
    if (-not $DryRun -and (Test-Path -LiteralPath $RelayDir)) {
        Get-ChildItem -LiteralPath $RelayDir -Filter 'THelpBridge*.exe' | Remove-Item -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $Relay) { Say '!!' 'AI 프로그램이 연결 프로그램을 쓰는 중입니다. AI 프로그램을 끄고 한 번 더 실행하면 지워집니다.' }
        else { Say 'OK' '연결 프로그램을 지웠습니다' }
    }
    Write-Host ''
    return
}

if (Test-Path -LiteralPath $AgentExe) { Say 'OK' 'TeleHelp 상담원 프로그램이 있습니다' }
else { Say '!!' "TeleHelp 상담원 프로그램이 없습니다. 먼저 받아 로그인해 주세요: $Site/download/THelpAgent.exe" }

if (-not $Check) { Install-Relay }
foreach ($c in $targets) { if ($Supported -notcontains $c) { Say '--' "$($Titles[$c]): 공식 지원 밖입니다(직접 고르셔서 등록합니다)" } }

if (-not $targets.Count) { Say '!!' 'Codex · Claude Code 를 찾지 못했습니다. 설치한 뒤 다시 실행해 주세요(다른 MCP 프로그램은 문의해 주세요).' }
$failed = 0
foreach ($c in $targets) {
    try {
        $r = Set-Client $c $false
        if ($r -eq 'same') { Say 'OK' "$($Titles[$c]): 등록돼 있습니다" }
        elseif ($r -eq 'renamed') {
            if ($Check) { Say '!!' "$($Titles[$c]): 옛 이름($OldName)으로 등록돼 있습니다. 설치를 다시 실행하면 $Name 로 바뀝니다" }
            elseif ($DryRun) { Say '--' "$($Titles[$c]): 이름을 $OldName 에서 $Name 로 바꿉니다" }
            else { Say 'OK' "$($Titles[$c]): 이름을 $OldName 에서 $Name 로 바꿨습니다" }
        }
        elseif ($Check) { Say '!!' "$($Titles[$c]): 등록돼 있지 않습니다" }
        elseif ($DryRun) { Say '--' "$($Titles[$c]): 등록합니다" }
        else { Say 'OK' "$($Titles[$c]): 등록했습니다" }
    } catch { $failed++; Say 'XX' "$($Titles[$c]): $($_.Exception.Message)" }
}

if (Test-Path -LiteralPath $Relay) {
    $t = Test-Relay
    Say 'OK' "연결 프로그램 $($t.Version) 응답, 도구 $($t.Tools)개"
    if ($t.Verdict -eq 'ok') { Say 'OK' '지금 상담에 연결됩니다' }
    elseif ($t.Verdict -eq 'no_session') { Say '--' '지금은 열린 상담이 없습니다(상담원 프로그램으로 고객과 연결하면 자동으로 붙습니다)' }
    else { Say '!!' $t.Next }
} elseif ($Check) { Say '!!' '연결 프로그램이 없습니다(설치 전)' }

if (-not $Check -and -not $DryRun -and $targets.Count -and -not $failed) {
    Write-Host ''
    Write-Host '다음에 할 일' -ForegroundColor White
    Write-Host '  1. AI 프로그램을 껐다 켭니다(같은 Windows 사용자, 관리자 권한 없이).'
    Write-Host '  2. TeleHelp 상담원 프로그램으로 고객과 연결합니다.'
    Write-Host '  3. AI 에게 "TeleHelp 연결 확인해줘" 라고 말합니다.'
}
Write-Host ''
if ($failed) { throw "AI 프로그램 $failed 개는 등록하지 못했습니다(위 [XX] 줄)." }
