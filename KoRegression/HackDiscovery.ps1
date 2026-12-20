# tools/Patch.ps1 에서 가져온 탐색 함수만 포함한다.
function Test-GameDir([string]$Dir) {
    if ([string]::IsNullOrWhiteSpace($Dir)) { return $false }
    try { return [IO.Directory]::Exists([IO.Path]::Combine($Dir, 'cpk')) } catch { return $false }
}
function Find-GameDir {
    $roots = New-Object System.Collections.Generic.List[string]
    foreach ($v in @(${env:ProgramFiles(x86)}, $env:ProgramFiles)) { if ($v) { $roots.Add([IO.Path]::Combine($v, 'Steam')) } }
    foreach ($d in [IO.DriveInfo]::GetDrives()) {
        try { if ($d.DriveType -ne [IO.DriveType]::Fixed -or -not $d.IsReady) { continue } } catch { continue }
        foreach ($s in 'Steam', 'SteamLibrary', 'Program Files (x86)\Steam', 'Program Files\Steam', 'Games\Steam', 'Games\SteamLibrary', 'Games') { $roots.Add($d.Name + $s) }
    }
    $libs = New-Object System.Collections.Generic.List[string]
    foreach ($r in $roots) {
        try {
            if (-not [IO.Directory]::Exists([IO.Path]::Combine($r, 'steamapps'))) { continue }
            $libs.Add($r)
            $vdf = [IO.Path]::Combine($r, 'steamapps\libraryfolders.vdf')
            if (-not [IO.File]::Exists($vdf)) { continue }
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '(?im)^\s*"(?:path|\d+)"\s+"([^"\r\n]+)"')) {
                $libs.Add(($m.Groups[1].Value -replace '\\\\', '\'))
            }
        } catch {}
    }
    foreach ($lib in $libs) {
        try {
            $cand = [IO.Path]::Combine($lib, 'steamapps\common\hackGU')
            if (Test-GameDir $cand) { return $cand }
        } catch {}
    }
    return ''
}

