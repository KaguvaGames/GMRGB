# Build the GMRGB demo with Igor on Windows and run the demo's unattended autotest.
# Run it inside the logged-in desktop session (run_task.ps1 does that from SSH). Output: <Work>\out.
#   powershell -ExecutionPolicy Bypass -File tools\windows\run_windows.ps1 [-Work C:\gmx\rgb\work] [-Project <folder of GMRGB.yyp>]
# Then the crash test, if tests\native\run_win.ps1 has been run: the game lights a fake OpenRGB server and is killed.
param(
    [string]$Work = 'C:\gmx\rgb\work',
    [string]$Project = '',
    [int]$Seconds = 180,
    [switch]$NoAutotest
)
$ErrorActionPreference = 'Continue'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if (-not $Project) { $Project = "$repo\source\GMRGB_gml" }
$out = "$Work\out"
New-Item -ItemType Directory -Force $Work, $out | Out-Null
Get-ChildItem $out -File -ErrorAction SilentlyContinue | Remove-Item -Force

# --- demo with Igor (a fresh cache every run: a cached build can run stale GML) ---
$rtRoot = 'C:\ProgramData\GameMakerStudio2\Cache\runtimes'
$rt = (Get-ChildItem $rtRoot -Directory -Filter 'runtime-*' | Sort-Object { [version]($_.Name -replace 'runtime-', '') } -Descending | Select-Object -First 1).FullName
$igor = Join-Path $rt 'bin\igor\windows\x64\Igor.exe'
$runner = Join-Path $rt 'windows\x64\Runner.exe'
$uf = Get-ChildItem "$env:APPDATA\GameMakerStudio2" -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'licence.plist') } | Select-Object -First 1
"runtime: $rt"
$copy = "$Work\project"
Remove-Item -Recurse -Force "$Work\cache", "$Work\temp", "$Work\bin", $copy -ErrorAction SilentlyContinue
robocopy $Project $copy /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
$bin = "$Work\bin"
New-Item -ItemType Directory -Force $bin | Out-Null
Push-Location $Work
& $igor -j=8 "--project=$copy\GMRGB.yyp" "--rp=$rt" "--uf=$($uf.FullName)" "--cache=$Work\cache" "--temp=$Work\temp" "--of=$bin\game.win" "--tf=$Work\game.zip" -r=VM -- windows PackageZip *> "$out\igor.log"
Pop-Location
if (-not (Test-Path "$Work\game.zip")) { 'COMPILE FAILED'; Select-String -Path "$out\igor.log" -Pattern 'error' | Select-Object -First 30 | ForEach-Object { $_.Line }; Get-Content "$out\igor.log" -Tail 25; exit 1 }
'build ok'
Expand-Archive "$Work\game.zip" -DestinationPath $bin -Force
Get-ChildItem $bin -Filter *.dll | ForEach-Object { "  bin: $($_.Name) $($_.Length)" }

# --- run ---
$save = Join-Path $env:LOCALAPPDATA 'GMRGB'
Get-ChildItem $save -Filter 'gmrgb_autotest_*' -ErrorAction SilentlyContinue | Remove-Item -Force
$runArgs = "-game `"$bin\data.win`" -debugoutput `"$out\runner.log`""
$env:GMRGB_CRASH = ''
$native = "$repo\tests\native\build"
if (Test-Path "$native\fake_logitech.dll") { $env:GMRGB_FAKE_LOGITECH = "$native\fake_logitech.dll"; $env:GMRGB_FAKE_LOGITECH_LOG = "$save\gmrgb_autotest_logitech.txt" }
if (-not $NoAutotest) { $env:GMRGB_AUTOTEST = '1'; $runArgs += ' -rgb_autotest' }
$p = Start-Process -FilePath $runner -ArgumentList $runArgs -WorkingDirectory $bin -PassThru
if (-not $p.WaitForExit($Seconds * 1000)) { $p.Kill(); 'TIMEOUT' }
"exit code: $($p.ExitCode)"
Get-ChildItem $save -Filter 'gmrgb_autotest_*' -ErrorAction SilentlyContinue | Copy-Item -Destination $out
'---- runner log (filtered)'
Select-String -Path "$out\runner.log" -Pattern 'ERROR|exception|unhandled|GMRGB demo\] .*error' | ForEach-Object { $_.Line } | Select-Object -First 40
'---- autotest log'
if (Test-Path "$out\gmrgb_autotest_log.txt") { Get-Content "$out\gmrgb_autotest_log.txt" } else { '(none)' }

# --- the crash test ---
if ($NoAutotest -or -not (Test-Path "$native\fake_openrgb.exe")) { exit }
$env:GMRGB_AUTOTEST = ''
$env:GMRGB_CRASH = '16999'
foreach ($how in 'killed', 'quit')
{
    $env:GMRGB_CRASH_QUIT = $(if ($how -eq 'quit') { '1' } else { '' })
    $server = Start-Process -FilePath "$native\fake_openrgb.exe" -ArgumentList "16999 150 `"$out\crash_$how.log`"" -WindowStyle Hidden -PassThru
    $g = Start-Process -FilePath $runner -ArgumentList "-game `"$bin\data.win`" -debugoutput `"$out\crash_runner.log`"" -WorkingDirectory $bin -PassThru
    # Wait until it lights something: a busy computer can take long to start the game
    for ($i = 0; $i -lt 240 -and @(Get-Content "$out\crash_$how.log" -ErrorAction SilentlyContinue | Where-Object { $_ -match 'id=1050' }).Count -lt 3; $i++) { Start-Sleep -Milliseconds 500 }
    Start-Sleep -Seconds 2
    if ($how -eq 'killed') { $g.Kill() }
    $server.WaitForExit(160000) | Out-Null
    if (-not $g.HasExited) { $g.Kill() }
    "---- the game was $how"
    Get-Content "$out\crash_$how.log" | ForEach-Object { if ($_.Length -gt 150) { $_.Substring(0, 150) + '...' } else { $_ } }
}
Start-Sleep -Seconds 1
"guards left running: $(@(Get-Process gmrgb_guard -ErrorAction SilentlyContinue).Count)"
