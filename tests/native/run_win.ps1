# Builds and runs the native tests on Windows (Visual Studio Build Tools). Logitech's DLL is replaced by fake_logitech.cpp
$ErrorActionPreference = 'Continue'
$here = $PSScriptRoot; $src = (Resolve-Path "$here\..\..\source\GMRGB_gml\extensions\GMRGB\source").Path
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
New-Item -ItemType Directory -Force "$here\build" | Out-Null
Set-Content "$here\build\b.cmd" -Encoding ascii -Value @"
@echo off
call "$vs\VC\Auxiliary\Build\vcvars64.bat" >nul
cd /d "$here\build"
cl /nologo /std:c++17 /EHsc /W4 /MT /Fe:guard_test.exe ..\guard_test.cpp "$src\src\native\rgb_guard.cpp" ws2_32.lib
cl /nologo /std:c++17 /EHsc /W4 /MT /D_CRT_SECURE_NO_WARNINGS /Fe:fake_openrgb.exe ..\fake_openrgb.cpp ws2_32.lib
cl /nologo /std:c++17 /EHsc /W4 /MT /LD /D_CRT_SECURE_NO_WARNINGS /Fe:fake_logitech.dll ..\fake_logitech.cpp
"@
cmd /c "$here\build\b.cmd"
Copy-Item "$src\..\gmrgb_guard.exe" "$here\build\" -Force
& "$here\build\guard_test.exe"
