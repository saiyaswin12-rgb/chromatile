<#
.SYNOPSIS
  Runs Chromatile build sessions (SESSIONS.md S01-S54 plus S06b) unattended,
  one fresh Claude Code context per session. Stops with exit code 4 at each
  human gate (after S13, S18, S24, S27); tick the gate in USER_ACTIONS.md and
  run the script again to continue.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\run-sessions.ps1
  powershell -ExecutionPolicy Bypass -File .\run-sessions.ps1 -MaxSessions 3
  powershell -ExecutionPolicy Bypass -File .\run-sessions.ps1 -StopAfter S13
  powershell -ExecutionPolicy Bypass -File .\run-sessions.ps1 -PermissionMode bypassPermissions
#>
param(
    [int]$MaxSessions = 60,                 # safety cap on loop iterations
    [string]$StopAfter = "",                # e.g. "S13" - stop once this session completes
    [ValidateSet("auto", "acceptEdits", "bypassPermissions", "dontAsk")]
    [string]$PermissionMode = "auto",
    [string]$Model = "",                    # optional, e.g. "opus"
    [int]$RetryDelayMinutes = 15,           # wait before retrying a crashed/limited run
    [int]$MaxRetries = 4
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()
Set-Location $PSScriptRoot

$logDir = Join-Path $PSScriptRoot ".session-logs"
New-Item -ItemType Directory -Force $logDir | Out-Null

$prompt = @'
You are running ONE session of the Chromatile build plan, unattended, in a fresh context.

Follow SESSIONS.md "How each session runs" exactly (start ritual, announce, steps, verify, end ritual + handoff checklist + commit). If CLAUDE.md / PROGRESS.md do not exist yet, the current session is S01.

Run ONLY the current session's block, then stop. Do NOT continue into the next block's start ritual - an external runner starts a fresh context for the next session. If the session is already half done ("Resume S<NN> at step X" in PROGRESS.md), resume it. Session order is the order of the blocks in SESSIONS.md (S06b comes after S06).

Human gates (BUILD_PLAN 0.5): if a GATE-S<NN> item in USER_ACTIONS.md is unticked and not waived in FEEDBACK.md, process any new FEEDBACK.md items, start no session, and report GATE for that gate's session. A session that ends by opening its own gate also reports GATE, not COMPLETE.

As the very last line of your final reply, print exactly one of:
SESSION_RESULT: S<NN> COMPLETE     (every step is done or deferred, committed)
SESSION_RESULT: S<NN> GATE         (S<NN> is done and committed; its human gate is open and waiting for the user)
SESSION_RESULT: S<NN> PARTIAL      (progress committed and "Resume S<NN> at step X" written; needs another run)
SESSION_RESULT: S<NN> BLOCKED      (a hard stop as defined by BUILD_PLAN; nothing more can be done unattended)
SESSION_RESULT: ALL_DONE           (every session block, S01-S54 and S06b, was already complete before you started)
'@

function Exclude-LogsFromGit {
    $exclude = Join-Path $PSScriptRoot ".git\info\exclude"
    if ((Test-Path $exclude) -and -not (Select-String -Path $exclude -SimpleMatch ".session-logs/" -Quiet)) {
        Add-Content -Path $exclude -Value ".session-logs/"
    }
}

function Invoke-OneSession([int]$n) {
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $log = Join-Path $logDir ("run{0:D2}-{1}.log" -f $n, $stamp)
    $cliArgs = @("-p", $prompt, "--permission-mode", $PermissionMode)
    if ($Model) { $cliArgs += @("--model", $Model) }

    Write-Host ("[{0}] Run #{1} started  (log: {2})" -f (Get-Date -Format "HH:mm:ss"), $n, $log) -ForegroundColor Cyan
    $output = & claude @cliArgs
    $code = $LASTEXITCODE
    $output | Out-File -FilePath $log -Encoding utf8
    $output | Select-Object -Last 15 | ForEach-Object { Write-Host "    $_" }
    return [pscustomobject]@{ Code = $code; Output = ($output -join "`n"); Log = $log }
}

$lastId = ""; $sameCount = 0; $noMarker = 0

for ($i = 1; $i -le $MaxSessions; $i++) {
    Exclude-LogsFromGit

    # Run, retrying on CLI failures (usage limits, network, crashes)
    $attempt = 0
    do {
        $r = Invoke-OneSession $i
        if ($r.Code -eq 0) { break }
        $attempt++
        if ($attempt -gt $MaxRetries) { Write-Host "claude exited $($r.Code) $attempt times - stopping." -ForegroundColor Red; exit 1 }
        Write-Host "claude exited $($r.Code); retrying in $RetryDelayMinutes min ($attempt/$MaxRetries)..." -ForegroundColor Yellow
        Start-Sleep -Seconds ($RetryDelayMinutes * 60)
    } while ($true)

    $m = [regex]::Matches($r.Output, 'SESSION_RESULT:\s*(ALL_DONE|(S\d{2}[a-z]?)\s+(COMPLETE|PARTIAL|BLOCKED|GATE))')
    if ($m.Count -eq 0) {
        $noMarker++
        Write-Host "No SESSION_RESULT marker found ($noMarker/2). See $($r.Log)" -ForegroundColor Yellow
        if ($noMarker -ge 2) { Write-Host "Stopping." -ForegroundColor Red; exit 1 }
        continue
    }
    $noMarker = 0
    $hit = $m[$m.Count - 1]

    if ($hit.Groups[1].Value -eq "ALL_DONE") { Write-Host "All sessions complete." -ForegroundColor Green; exit 0 }

    $id = $hit.Groups[2].Value; $status = $hit.Groups[3].Value
    Write-Host "=> $id $status" -ForegroundColor Green

    if ($status -eq "GATE") {
        Write-Host "Human gate GATE-$id is open. Do the steps for GATE-$id in USER_ACTIONS.md, write notes in FEEDBACK.md, tick the item, then run this script again." -ForegroundColor Magenta
        exit 4
    }
    if ($status -eq "BLOCKED") { Write-Host "$id is blocked - check USER_ACTIONS.md and PROGRESS.md." -ForegroundColor Red; exit 2 }
    if ($status -eq "COMPLETE" -and $StopAfter -and $id -eq $StopAfter) { Write-Host "Reached -StopAfter $StopAfter." -ForegroundColor Green; exit 0 }

    # Stall guard: the same session reported PARTIAL 3 runs in a row
    if ($status -eq "PARTIAL") {
        if ($id -eq $lastId) { $sameCount++ } else { $sameCount = 1 }
        if ($sameCount -ge 3) { Write-Host "$id stayed PARTIAL for 3 runs - stopping for review." -ForegroundColor Red; exit 3 }
    } else { $sameCount = 0 }
    $lastId = $id
}

Write-Host "Hit -MaxSessions $MaxSessions." -ForegroundColor Yellow
