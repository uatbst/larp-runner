# Names the game's folder (the one holding game_scarlett_master.exe) in game-dir.txt, in the package's
# folder. Started by configure.cmd.
#
#   configure.cmd                 asks for the folder
#   configure.cmd -GameDir D:\Games\Game
param([string]$GameDir)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSScriptRoot

# Report setup/write failures consistently to the calling batch file.
trap {
    [Console]::Error.WriteLine("configuration failed: {0}", $_.Exception.Message)
    exit 1
}

if (-not $GameDir) { $GameDir = Read-Host 'Folder of the game (the one with game_scarlett_master.exe)' }
$GameDir = $GameDir.Trim().Trim('"')
# Literal resolution accepts valid Windows paths containing wildcard characters.
if (-not (Test-Path -LiteralPath (Join-Path $GameDir 'game_scarlett_master.exe') -PathType Leaf)) {
    throw "no game_scarlett_master.exe in $GameDir"
}
$GameDir = (Resolve-Path -LiteralPath $GameDir).Path

$file = Join-Path $here 'game-dir.txt'
$GameDir | Set-Content -LiteralPath $file -Encoding utf8
Write-Host "game folder: $GameDir"
Write-Host 'now start series-x.cmd or series-s.cmd'
exit 0
