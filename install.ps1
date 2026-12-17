# TeleHelp MCP installer (entry point). ASCII only on purpose: it runs the same from "irm | iex",
# from a downloaded ZIP and from Windows PowerShell 5.1 with any code page.
# The real work is in src/setup.ps1 (Korean, UTF-8).
#
#   irm https://raw.githubusercontent.com/Anvero-ai/TeleHelp-MCP/main/install.ps1 | iex
#   .\install.ps1 -Client codex,claude-code | -Check | -DryRun | -Uninstall
param(
    [string[]]$Client = @('auto'),
    [switch]$Uninstall,
    [switch]$Check,
    [switch]$DryRun
)
# Child scope: "iex" runs in the caller's session, so nothing may leak into it (and never call "exit").
& {
    $ErrorActionPreference = 'Stop'
    $file = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'src\setup.ps1' } else { '' }
    if ($file -and (Test-Path -LiteralPath $file)) {
        $code = [IO.File]::ReadAllText($file, [Text.Encoding]::UTF8)
    } else {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $web = New-Object Net.WebClient
        $web.Encoding = [Text.Encoding]::UTF8
        $code = $web.DownloadString('https://raw.githubusercontent.com/Anvero-ai/TeleHelp-MCP/main/src/setup.ps1')
    }
    & ([scriptblock]::Create($code.TrimStart([char]0xFEFF))) -Client $Client -Uninstall:$Uninstall -Check:$Check -DryRun:$DryRun
}
