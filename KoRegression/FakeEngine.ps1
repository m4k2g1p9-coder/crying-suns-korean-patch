param([string]$Mode, [string]$GameDir)
$ErrorActionPreference = 'Stop'
$plan = [IO.File]::ReadAllText("$PSScriptRoot/plan.json") | ConvertFrom-Json
if ($GameDir -cne $plan.dir -or $Mode -ne $plan.mode -or $args.Count) { throw 'Unexpected engine arguments' }
# Never write through a path supplied by the installer.
$file = $plan.file
$backup = "$file.bak"
$trace = "$PSScriptRoot/called.json"
if ([IO.File]::Exists($trace)) { throw 'Duplicate engine call' }
[IO.File]::WriteAllText($trace, (@{mode=$Mode; dir=$GameDir; code=$plan.code} | ConvertTo-Json))
[Console]::Out.WriteLine('MOCK-OUT')
[Console]::Error.WriteLine('MOCK-ERR')
if ($plan.code -eq 0 -and $plan.mutate) {
    switch ($Mode) {
        Install {
            [IO.File]::Copy($file,$backup)
            [IO.File]::WriteAllText($file,'patched')
        }
        Restore {
            [IO.File]::Copy($backup,$file,$true)
            [IO.File]::Delete($backup)
        }
        default { throw 'Unexpected mode' }
    }
}
exit ([int]$plan.code)
