[CmdletBinding()]
param([Parameter(Mandatory)][string]$Path)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$r = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
$games = 'catherine-classic','crying-suns','hack-gu','shadows','vtm-new-york'
$ids = 'roundtrip','child-folder','steam-vdf','steam-no-f','steam-manifest','missing-folder','wrong-folder','missing-engine','failure','warning','accepted'
$noF = @($r.cases | Where-Object id -eq 'steam-no-f')
$okF = @($noF | Where-Object status -eq 'pass').Count
$lines = @(
    '## KoSetup Windows regression'
    "PowerShell $($r.powershell) | F: present = $($r.hostF)"
    "Passed $($r.passed)/55 | Failed $($r.failed) | Skipped $($r.skipped)"
    "Missing F: passed $okF/5"
    foreach ($c in $noF) { "- $($c.game) -- $($c.status)" }
)
$lines | ForEach-Object { Write-Host $_ }
if ($env:GITHUB_STEP_SUMMARY) { $lines | Add-Content -LiteralPath $env:GITHUB_STEP_SUMMARY -Encoding UTF8 }
if ($r.schemaVersion -ne 1 -or $r.validationOnly -ne $false -or $r.powershell -notmatch '^5\.1\.' -or
    $r.hostF -isnot [bool] -or $r.hostF -or [Environment]::GetLogicalDrives() -contains 'F:\') {
    throw 'Expected Windows PowerShell 5.1 execution with F: absent'
}
if ($r.errors.Count -or $r.exitCode -ne 0 -or $r.games.Count -ne 5 -or $r.cases.Count -ne 55 -or
    $r.passed -ne 55 -or $r.failed -ne 0 -or $r.skipped -ne 0 -or $okF -ne 5) {
    throw 'Expected 55 passes including all five steam-no-f cases. Inspect results.json.'
}
foreach ($game in $games) {
    $keys = @($r.games | Where-Object { $_.key.StartsWith("$game.json#0 ") })
    if ($keys.Count -ne 1) { throw "Missing or duplicate game $game" }
    $cases = @($r.cases | Where-Object game -eq $keys[0].key)
    foreach ($id in $ids) {
        $match = @($cases | Where-Object id -eq $id)
        if ($match.Count -ne 1 -or $match[0].status -ne 'pass') { throw "Expected one pass for $game/$id" }
    }
    $c = $cases | Where-Object id -eq 'steam-no-f'
    $s = $c.steps[0]
    if ($c.missingLibrary -ne 'F:\MissingSteamLibrary' -or $s.action -ne 'install' -or
        $s.processExit -ne 0 -or $s.testOut.exit -ne 0 -or $s.engine.code -ne 0 -or
        $s.expectedDir -notmatch '^[a-eg-z]:\\' -or $s.engine.dir -ne $s.expectedDir -or
        $s.testOut.dir -ne $s.expectedDir -or $s.data -ne 'patched' -or
        ($game -eq 'hack-gu' -and $c.hackDiscovery -ne $s.expectedDir)) {
        throw "Missing installation evidence for $game/steam-no-f"
    }
}
