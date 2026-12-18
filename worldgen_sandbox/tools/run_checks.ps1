# Runs the test suites and a batch of seeds side by side.
#   powershell -ExecutionPolicy Bypass -File tools\run_checks.ps1 [-Seeds 200] [-From 1] [-Workers 8] [-SkipTests]
param(
    [int]$Seeds = 200, [int]$From = 1, [int]$Workers = 8, [switch]$SkipTests,
    [string]$Godot = "$env:USERPROFILE\Desktop\Godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
)
$root = Split-Path $PSScriptRoot
$out = Join-Path $root 'out'
New-Item -ItemType Directory -Force $out | Out-Null
Remove-Item (Join-Path $out 'seeds-*') -ErrorAction SilentlyContinue   # old reports would mix with new ones
$jobs = @()
function Start-Part($name, $script, $extra) {
    $log = Join-Path $out "$name.log"
    $a = @('--headless', '--path', "`"$root`"", '-s', $script, '--') + $extra
    $p = Start-Process $Godot -ArgumentList $a -PassThru -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    $null = $p.Handle   # keeps ExitCode readable after exit
    [pscustomobject]@{ Name = $name; Proc = $p; Log = $log }
}
if (-not $SkipTests) {
    foreach ($s in 'levels', 'water', 'collapse', 'checker', 'gen') {
        $jobs += Start-Part "test-$s" 'res://tests/run_tests.gd' @("--suite=$s")
    }
}
$per = [math]::Ceiling($Seeds / $Workers)
for ($i = 0; $i -lt $Seeds; $i += $per) {
    $n = [math]::Min($per, $Seeds - $i)
    $jobs += Start-Part "seeds-$($From + $i)" 'res://tools/batch.gd' @("--from=$($From + $i)", "--count=$n", "--out=res://out/seeds-$($From + $i).json")
}
$bad = 0
foreach ($j in $jobs) {
    $j.Proc.WaitForExit()
    Get-Content $j.Log | Where-Object { $_ -and $_ -notmatch '^Godot Engine' }
    $errors = Get-Content "$($j.Log).err" | Where-Object { $_ -match 'ERROR' }
    if ($errors) { "$($j.Name): script errors"; $errors | Select-Object -First 5 }
    if ($j.Proc.ExitCode -ne 0 -or $errors) { $bad++ }
}
if ($bad) { "FAILED: $bad of $($jobs.Count) parts"; exit 1 }
"ALL OK: $($jobs.Count) parts"
