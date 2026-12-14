# Builds GMRGB.dll on the Windows PC (run over SSH; the repo is copied to C:\gmx\rgb\repo by tools/to_win.sh)
$ErrorActionPreference = 'Continue'
$env:PATH = "C:\SDKs\tools\cmake-4.5.1-windows-x86_64\bin;C:\SDKs\tools\ninja;$env:PATH"
Set-Location 'C:\gmx\rgb\repo\source\GMRGB_gml\extensions\GMRGB\source'
cmake --preset win-x64-release 2>&1 | Select-Object -Last 6
cmake --build --preset win-x64-release 2>&1 | Select-String -Pattern 'error|warning C|warning:|-> |Build succeeded|FAILED' | Select-Object -First 60
Get-ChildItem ..\*.dll | Select-Object Name, Length, LastWriteTime
