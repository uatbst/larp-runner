# Starts the game with the program in this folder, in its window, and waits for it to end. Started by
# series-x.cmd (the game sees an Xbox Series X) and series-s.cmd (which passes -SeriesS); both hand on
# -Intro, which keeps the game's intro video.
#
# The game's folder is read from game-dir.txt (configure.cmd writes it), the frame-rate cap and the
# stream budget from options.ini, both in the package's folder, at each launch. The shader cache, the
# game's saves and settings, and the log stay there too: cache\, data\, logs\play.log (written anew at
# each launch).
param([switch]$Intro, [switch]$SeriesS)
$ErrorActionPreference = 'Stop'
$bin = $PSScriptRoot
$here = Split-Path -Parent $bin

# Convert fatal setup/I/O errors to a clear message and stable failure exit code.
trap {
    [Console]::Error.WriteLine("launch failed: {0}", $_.Exception.Message)
    exit 1
}

# Literal path checks prevent wildcard characters in installation paths from being expanded.
$gameFile = Join-Path $here 'game-dir.txt'
if (-not (Test-Path -LiteralPath $gameFile -PathType Leaf)) { throw 'no game-dir.txt: run configure.cmd first' }
$gameDir = (Get-Content -LiteralPath $gameFile -TotalCount 1).Trim()
$title = Join-Path $gameDir 'game_scarlett_master.exe'
if (-not (Test-Path -LiteralPath $title -PathType Leaf)) { throw "no game at ${title}: run configure.cmd again" }

# options.ini: `key = value` lines, `;` starts a comment. A key left out keeps the value below.
# Keep unknown legacy keys non-fatal while rejecting invalid values for supported options.
$ini = Join-Path $here 'options.ini'
$opt = @{ frame_rate = '60'; stream_budget = 'default' }
if (Test-Path -LiteralPath $ini -PathType Leaf) {
    foreach ($line in Get-Content -LiteralPath $ini) {
        $t = ($line -replace '[;#].*$', '').Trim()
        if (-not $t) { continue }
        $parts = $t -split '=', 2
        if ($parts.Count -ne 2) { Write-Warning "${ini}: skipped, not an option of this version: $line"; continue }
        $k = $parts[0].Trim().ToLowerInvariant()
        $v = $parts[1].Trim().ToLowerInvariant()
        # A key this version does not know (left from an older package, as wave_lanes) is skipped, not fatal.
        if (-not $opt.ContainsKey($k)) { Write-Warning "${ini}: skipped, not an option of this version: $line"; continue }
        $opt[$k] = $v
    }
}
if ($opt['frame_rate'] -notin '30', '40', '60') {
    throw "${ini}: frame_rate is 30, 40 or 60, not $($opt['frame_rate'])"
}
if ($opt['stream_budget'] -notmatch '^(default|[1-9][0-9]{0,6})$') {
    throw "${ini}: stream_budget is default or a number of MB (as 2000), not $($opt['stream_budget'])"
}

# Only these switches: none taken over from the shell this is started in.
Get-ChildItem env:LARP_* | ForEach-Object { Remove-Item "env:$($_.Name)" }
$env:LARP_CACHE_DIR = Join-Path $here 'cache'
$env:LARP_DATA_DIR = Join-Path $here 'data'
$env:LARP_FRAME_RATE = $opt['frame_rate']
$env:LARP_DLSS_PATH = Join-Path $bin 'dlss'
$env:LARP_FSR_PATH = Join-Path $bin 'fsr'
$env:LARP_DS_TRIGGERS = '1'
$env:LARP_PROMPTS = 'auto'
$env:LARP_TRAINER = '1'
# Optional: uncomment to enable MFGUnlocker (DLSS FG on RTX 30-series) or HDR10 output:
# $env:LARP_MFG_UNLOCKER = '1'
# $env:LARP_HDR = '1'

# .NET directory creation treats install paths literally and avoids wildcard expansion.
$logs = Join-Path $here 'logs'
foreach ($directory in @($env:LARP_CACHE_DIR, $env:LARP_DATA_DIR, $logs)) {
    $null = [System.IO.Directory]::CreateDirectory($directory)
}
$log = Join-Path $logs 'play.log'
$stderrLog = "$log.err"
$args_ = @('run', "`"$title`"", '--execute')
if ($SeriesS) { $args_ += @('--console', 'series-s') }
if ($opt['stream_budget'] -ne 'default') { $args_ += @('--stream-budget', $opt['stream_budget']) }
$args_ += '--'
if (-not $Intro) { $args_ += '-skipToIIS' }
# LarpCity build line
$buildFile = Join-Path $here 'BUILD.txt'
if (Test-Path -LiteralPath $buildFile) { Write-Host ((Get-Content -LiteralPath $buildFile -TotalCount 1) + ' - official builds: github.com/larpcity/larp/releases') }
Write-Host "game: $title, as an Xbox Series $(if ($SeriesS) { 'S' } else { 'X' })"
Write-Host "options.ini: $($opt['frame_rate']) frames a second, stream budget $($opt['stream_budget'])"
Write-Host "log:  $log"
$larpExe = Join-Path $bin 'larp.exe'
if (-not (Test-Path -LiteralPath $larpExe -PathType Leaf)) { throw "missing launcher: $larpExe" }
# Set the child working directory directly; don't mutate the caller's PowerShell location.
$p = Start-Process -FilePath $larpExe -WorkingDirectory $here -ArgumentList $args_ -NoNewWindow -PassThru `
    -RedirectStandardOutput $log -RedirectStandardError $stderrLog
$null = $p.Handle
$p.WaitForExit()
# Merge stderr only when the redirect file exists, then return the child's exact exit code.
if (Test-Path -LiteralPath $stderrLog -PathType Leaf) {
    Get-Content -LiteralPath $stderrLog | Add-Content -LiteralPath $log
    Remove-Item -LiteralPath $stderrLog
}
Write-Host "exit $($p.ExitCode)"
$childExitCode = $p.ExitCode
exit $childExitCode
