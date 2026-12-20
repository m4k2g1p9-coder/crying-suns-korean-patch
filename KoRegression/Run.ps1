[CmdletBinding()]
param(
    [string[]]$Config,
    [string]$Setup,
    [string]$Report,
    [ValidateRange(5,300)][int]$TimeoutSeconds = 40,
    [switch]$ValidateOnly
)
$ErrorActionPreference = 'Stop'
# Windows PowerShell 5.1 may not populate PSScriptRoot during parameter binding.
if (!$PSBoundParameters.ContainsKey('Config')) { $Config = @(Get-ChildItem -LiteralPath "$PSScriptRoot/configs" -Filter '*.json' -File | ForEach-Object FullName) }
if (!$PSBoundParameters.ContainsKey('Setup')) { $Setup = "$PSScriptRoot/KoSetup.ps1.fixture" }
if (!$PSBoundParameters.ContainsKey('Report')) { $Report = "$PSScriptRoot/results-$(Get-Date -Format yyyyMMdd-HHmmss-fff).json" }
$utf8 = New-Object Text.UTF8Encoding($true)
$results = New-Object Collections.ArrayList
$summary = [ordered]@{
    schemaVersion=1; startedUtc=[datetime]::UtcNow.ToString('o')
    platform=[Environment]::OSVersion.ToString(); powershell=$PSVersionTable.PSVersion.ToString()
    validationOnly=[bool]$ValidateOnly; setupSHA256=$null; hostF=$null
    games=@(); cases=$results; errors=@()
}
function Assert-That($condition,[string]$why) {
    if (!$condition) { throw $why }
}
function Make-Dir($path) { [void][IO.Directory]::CreateDirectory($path) }
function Save-Json($path,$value) {
    [IO.File]::WriteAllText($path,($value | ConvertTo-Json -Depth 24),$utf8)
}
function Read-Json($path) { [IO.File]::ReadAllText($path) | ConvertFrom-Json }
function Check-Game($g) {
    Assert-That ($g.name -and ($g.detect -or $g.detectAny) -and $g.steamDirs) 'Missing game name, markers or steamDirs'
    foreach ($key in 'detect','detectAny','steamDirs','subDirs') {
        foreach ($item in $g.$key) {
            Assert-That ($item -is [string] -and $item -notmatch '[\x00-\x1f:*?"<>|]' -and $item.Length -lt 160) "Unsafe $key"
            foreach ($part in ($item -split '[\\/]')) {
                Assert-That ($part -and $part -notmatch '[. ]$|^(con|prn|aux|nul|com\d|lpt\d)(\.|$)') "Unsafe path component [$part]"
            }
        }
    }
    foreach ($id in 'install','restore') {
        $actions = @($g.actions | Where-Object id -eq $id)
        Assert-That ($actions.Count -eq 1) "Expected one $id"
        $a = $actions[0]
        Assert-That ($a.run -match '^[\w.-]+\.ps1$' -and $a.label -and $a.args.Count -eq 4 -and
            ($a.args -join '|') -eq "-Mode|$id|-GameDir|{dir}") "Unsupported $id contract"
        Assert-That (!$a.okCodes -or $a.okCodes -contains 0) 'Expected success code 0'
    }
}
function Check-Syntax($path) {
    $issues = $null
    $null = [Management.Automation.Language.Parser]::ParseFile($path,[ref]$null,[ref]$issues)
    Assert-That (!$issues) "$path $issues"
}
function Invoke-SetupTest($selection,$actionId,$auto) {
    $output = "$package/test.json"
    [IO.File]::Delete($output)
    [IO.File]::Delete("$package/called.json")
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = "$PSHOME\powershell.exe"
    $psi.WorkingDirectory = $package
    $psi.UseShellExecute = $false
    $psi.Arguments = '-NoProfile -NonInteractive -STA -ExecutionPolicy Bypass -File "setup\KoSetup.ps1" -TestOut "' + $output + '" -TestAction ' + $actionId
    if (!$auto) { $psi.Arguments += ' -TestDir "' + $selection + '"' }
    foreach ($key in 'KOSETUP_DIR','KOSETUP_TESTOUT') { $psi.EnvironmentVariables.Remove($key) }
    foreach ($key in 'ProgramFiles','ProgramFiles(x86)') { $psi.EnvironmentVariables[$key] = $programs }
    $proc = [Diagnostics.Process]::Start($psi)
    try {
        if (!$proc.WaitForExit($TimeoutSeconds * 1000)) {
            & "$env:SystemRoot\System32\taskkill.exe" /PID $proc.Id /T /F | Out-Null
            throw "Timeout after $TimeoutSeconds seconds"
        }
        $step.processExit = $proc.ExitCode
        if ([IO.File]::Exists($output)) { $step.testOut = Read-Json $output }
        if ([IO.File]::Exists("$package/called.json")) { $step.engine = Read-Json "$package/called.json" }
        Assert-That ($proc.ExitCode -eq 0 -and $step.testOut -and !$step.testOut.fatal) 'Installer crashed or failed to produce TestOut'
        foreach ($k in 'dir','exit','notes','log','state') {
            Assert-That ($step.testOut.PSObject.Properties[$k]) "Missing TestOut.$k"
        }
    } finally { $proc.Dispose() }
}
function Run-Case($id) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $case = [ordered]@{game=$gameKey; id=$id; status='fail'; steps=@(); error=$null}
    [void]$results.Add($case)
    if ($id -eq 'steam-no-f' -and $summary.hostF) {
        $case.status = 'skip'
        $case.reason = 'F: exists on this host'
        $case.durationMs = 0
        return
    }
    $base = [IO.Path]::Combine($temp,[guid]::NewGuid().ToString('N').Substring(0,12))
    $package = "$base\패치 모음\tools"
    $here = "$package\setup"
    $programs = "$base\PF"
    $gameDir = "$base\한글 게임 폴더"
    $auto = $id -like 'steam-*'
    try {
        Make-Dir $here
        $g = $game | ConvertTo-Json -Depth 20 | ConvertFrom-Json
        $g.PSObject.Properties.Remove('process')
        $g.PSObject.Properties.Remove('extraDirs')
        $g.PSObject.Properties.Remove('steamAppId')
        $install = $g.actions | Where-Object id -eq install
        $restore = $g.actions | Where-Object id -eq restore
        $g.actions = @($install,$restore)
        $source = $original
        $case.isolatedDriveEnumeration = $auto
        if ($auto) {
            # Isolate host libraries. Keep the real VDF, ACF and game matching logic.
            $source = $source.Replace($driveCall,'@()')
            $apps = "$programs\Steam\steamapps"
            Make-Dir $apps
            $lib = "$base\다른 라이브러리"
            $missing = "$base\없는 경로"
            if ($id -eq 'steam-no-f') { $missing = 'F:\MissingSteamLibrary' }
            $vdf = '"path" "' + $missing.Replace('\','\\') + '"' + [Environment]::NewLine
            $vdf += '"path" "' + $lib.Replace('\','\\') + '"'
            [IO.File]::WriteAllText("$apps\libraryfolders.vdf",$vdf)
            $name = @($g.steamDirs)[0]
            if ($id -eq 'steam-manifest') {
                $name = '다른 게임 이름'
                $g | Add-Member NoteProperty steamAppId '987654' -Force
                Make-Dir "$lib\steamapps"
                [IO.File]::WriteAllText("$lib\steamapps\appmanifest_987654.acf",'"installdir" "' + $name + '"')
            }
            $gameDir = "$lib\steamapps\common\$name"
            $case.missingLibrary = $missing
        }
        [IO.File]::WriteAllText("$here\KoSetup.ps1",$source,$utf8)
        $selection = $gameDir
        if ($id -ne 'missing-folder') {
            Make-Dir $gameDir
            if ($id -ne 'wrong-folder') {
                $markers = @($g.detect)
                if ($g.detectAny) { $markers += @($g.detectAny)[0] }
                foreach ($rel in $markers) {
                    if (!$rel) { continue }
                    $marker = "$gameDir\$rel"
                    if ([IO.Path]::HasExtension($marker)) {
                        Make-Dir ([IO.Path]::GetDirectoryName($marker))
                        [IO.File]::WriteAllBytes($marker,[byte[]]@())
                    } else { Make-Dir $marker }
                }
            }
        }
        if ($id -eq 'child-folder') { $selection = "$gameDir\하위"; Make-Dir $selection }
        if ($id -in 'steam-no-f','steam-vdf' -and $g.detect -contains 'cpk' -and $name -eq 'hackGU') {
            # Scoped probe of the original discovery functions, without loading the patch engine.
            $probe = [IO.File]::ReadAllText("$PSScriptRoot/HackDiscovery.ps1").Replace($driveCall,'@()')
            $probe = $probe.Replace('${env:ProgramFiles(x86)}','$programs').Replace('$env:ProgramFiles','$programs')
            $case.hackDiscovery = & ([scriptblock]::Create($probe + "`nFind-GameDir"))
            Assert-That ($case.hackDiscovery -eq $gameDir) 'hackGU discovery failed'
        }
        $code = 0
        $kind = 'success'
        switch ($id) {
            'failure' { $code=37; $kind='failure' }
            'warning' { $code=9; $kind='warning'; $install | Add-Member NoteProperty warnCodes @(9) -Force }
            'accepted' { $code=7; $install | Add-Member NoteProperty okCodes @(0,7) -Force }
            'missing-engine' { $code=-1; $kind='startup' }
            'missing-folder' { $code=$null; $kind='blocked' }
        }
        Save-Json "$here\setup.json" @{title=$g.name; games=@($g)}
        # Install and restore share the same mock game only within this case.
        $file = "$gameDir\data.bin"
        if ($kind -ne 'blocked') { [IO.File]::WriteAllText($file,'original') }
        $modes = @('install')
        if ($id -eq 'roundtrip') { $modes += 'restore' }
        foreach ($mode in $modes) {
            $action = $g.actions | Where-Object id -eq $mode
            $expectCall = $kind -notin 'blocked','startup'
            $step = [ordered]@{action=$mode; expectedExit=$code; expectedDir=$gameDir; expectedCall=$expectCall; kind=$kind; processExit=$null; engine=$null; testOut=$null}
            $case.steps += $step
            if ($kind -ne 'startup') { [IO.File]::Copy("$PSScriptRoot/FakeEngine.ps1","$package\$($action.run)",$true) }
            $mutate = $id -ne 'wrong-folder'
            Save-Json "$package/plan.json" @{mode=$mode; dir=$gameDir; code=$code; file=$file; mutate=$mutate}
            Invoke-SetupTest $selection $mode $auto
            $r = $step.testOut
            $notes = $r.notes -join ' '
            Assert-That ($r.dir -ceq $gameDir) 'Unexpected game path'
            Assert-That ([object]::Equals($null,$r.exit) -eq [object]::Equals($null,$code) -and $r.exit -eq $code) 'Unexpected engine exit'
            Assert-That ([bool]$step.engine -eq $expectCall) 'Unexpected engine invocation count'
            if ($expectCall) {
                Assert-That ($step.engine.dir -ceq $gameDir -and $step.engine.mode -eq $mode -and $step.engine.code -eq $code) 'Engine argument mismatch'
                Assert-That ($r.log.Contains('MOCK-OUT') -and $r.log.Contains('MOCK-ERR')) 'Missing stdout/stderr'
            }
            if ($id -eq 'wrong-folder') {
                Assert-That ($notes.Contains('ASK: 이 폴더에서 게임 파일') -and $r.state.Contains('찾지 못했습니다')) 'Expected wrong-folder confirmation'
            } elseif ($kind -ne 'blocked') {
                Assert-That ($r.state -eq '게임 폴더를 확인했습니다.' -and !$notes.Contains('ASK: 이 폴더에서 게임 파일')) 'Expected valid game'
            }
            if ($action.confirm) { if ($kind -ne 'blocked') { Assert-That ($notes.Contains("ASK: $($action.confirm)")) 'Confirmation missing' } }
            switch ($kind) {
                success {
                    Assert-That ($r.log.Contains("[$($action.label)] 끝났습니다.") -and (!$action.done -or $notes.Contains($action.done))) 'Success notification missing'
                }
                blocked { Assert-That ($notes.Contains('없는 폴더') -and $r.state.Contains('없는 폴더') -and ![IO.Directory]::Exists($gameDir)) 'Missing folder not blocked' }
                failure { Assert-That ($r.log.Contains("실패했습니다. (코드 $code)") -and $notes.Contains('마치지 못했습니다')) 'Failure not reported' }
                warning { Assert-That ($r.log.Contains("일부만 끝났습니다. (코드 $code)") -and $notes.Contains('일부만')) 'Warning not reported' }
                startup { Assert-That ($notes.Contains('설치에 필요한 파일이 없습니다')) 'Missing engine not reported' }
            }
            if ($kind -ne 'blocked') {
                $patched = $mutate -and $code -eq 0 -and $mode -eq 'install'
                $expected = if ($patched) { 'patched' } else { 'original' }
                $step.data = [IO.File]::ReadAllText($file)
                $step.backup = [IO.File]::Exists("$file.bak")
                Assert-That ($step.data -ceq $expected -and $step.backup -eq $patched) 'Unexpected game or backup state'
                if ($patched) { Assert-That ([IO.File]::ReadAllText("$file.bak") -ceq 'original') 'Corrupt backup' }
            }
        }
        $case.status = 'pass'
    } catch { $case.error = "$_ at line $($_.InvocationInfo.ScriptLineNumber)" }
    finally {
        $case.durationMs = $watch.ElapsedMilliseconds
        Write-Host "$gameKey $id $($case.status) $($case.error)"
    }
}
$temp = $null
$driveCall = '[IO.DriveInfo]::GetDrives()'
$Report = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Report)
if ([IO.Path]::GetExtension($Report) -ne '.json' -or [IO.File]::Exists($Report)) {
    throw 'Use a new .json report path. Existing files are protected.'
}
try {
    $Setup = (Get-Item -LiteralPath $Setup).FullName
    $summary.setupSHA256 = (Get-FileHash -LiteralPath $Setup -Algorithm SHA256).Hash
    $original = [IO.File]::ReadAllText($Setup)
    Assert-That (($original.Split([string[]]@($driveCall),[StringSplitOptions]::None)).Count -eq 3) 'Review changed drive enumeration before running'
    foreach ($path in "$PSScriptRoot/FakeEngine.ps1","$PSScriptRoot/HackDiscovery.ps1") { Check-Syntax $path }
    $parseErrors = $null
    $null = [Management.Automation.Language.Parser]::ParseInput($original,[ref]$null,[ref]$parseErrors)
    Assert-That (!$parseErrors) "Installer syntax error $parseErrors"
    Assert-That ($Config.Count -gt 0) 'No configurations'
    if (!$ValidateOnly) {
        Assert-That ($PSVersionTable.PSEdition -eq 'Desktop' -and $PSVersionTable.PSVersion -ge [version]'5.1') 'Run with Windows PowerShell 5.1'
        $summary.hostF = [bool]([Environment]::GetLogicalDrives() -contains 'F:\')
        $candidate = [IO.Path]::Combine([IO.Path]::GetTempPath(),'ko-'+[guid]::NewGuid().ToString('N'))
        Assert-That ($candidate -match '^[a-eg-z]:\\') 'Use a local non-F TEMP directory'
        Make-Dir $candidate
        $temp = $candidate
    }
    foreach ($inputPath in $Config) {
        try {
            $resolved = (Get-Item -LiteralPath $inputPath).FullName
            $cfg = Read-Json $resolved
            Assert-That ($cfg.games) "Missing games in $inputPath"
            $index = 0
            foreach ($game in $cfg.games) {
                Check-Game $game
                $gameKey = "$([IO.Path]::GetFileName($resolved))#$index $($game.name)"
                $index++
                $summary.games += @{key=$gameKey; configSHA256=(Get-FileHash -LiteralPath $resolved -Algorithm SHA256).Hash}
                if ($ValidateOnly) { continue }
                foreach ($test in 'roundtrip','child-folder','steam-vdf','steam-no-f','steam-manifest','missing-folder','wrong-folder','missing-engine','failure','warning','accepted') {
                    Run-Case $test
                }
            }
        } catch { $summary.errors += "$inputPath $_" }
    }
} catch { $summary.errors += "$_" }
finally {
    if ($temp -and [IO.Directory]::Exists($temp)) {
        try { [IO.Directory]::Delete($temp,$true) } catch { $summary.errors += "Cleanup failed $_" }
    }
    $summary.finishedUtc = [datetime]::UtcNow.ToString('o')
    $summary.passed = @($results | Where-Object status -eq pass).Count
    $summary.skipped = @($results | Where-Object status -eq skip).Count
    $summary.failed = $results.Count - $summary.passed - $summary.skipped
    $summary.exitCode = if ($summary.errors.Count) { 2 } elseif ($summary.failed) { 1 } else { 0 }
    Save-Json $Report $summary
    Write-Host "$Report  passed=$($summary.passed) failed=$($summary.failed) skipped=$($summary.skipped) errors=$($summary.errors)"
}
exit $summary.exitCode
