# Compila UnravelingMagic.dll. Requer VS 2022 Build Tools (C++), CMake e vcpkg (padrao: %USERPROFILE%\vcpkg).
# CommonLibSSE-NG (alandtse/CommonLibVR, branch ng) em -CommonLib (padrao: %USERPROFILE%\umdev\CommonLibSSE).
param(
    [string]$BuildDir = "$env:USERPROFILE\umdev\build",
    [string]$Vcpkg = "$env:USERPROFILE\vcpkg",
    [string]$CommonLib = "$env:USERPROFILE\umdev\CommonLibSSE",
    [string]$OutDir = (Join-Path $PSScriptRoot "..\..\SKSE\Plugins")
)
# 'Continue': o cmake escreve mensagens normais no stderr, e no PowerShell 5.1 'Stop' as transforma em erro.
# Falhas reais sao detectadas pelo $LASTEXITCODE.
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
$env:VCPKG_ROOT = $Vcpkg
cmake -S $PSScriptRoot -B $BuildDir -G "Visual Studio 17 2022" -A x64 `
    "-DCMAKE_TOOLCHAIN_FILE=$Vcpkg/scripts/buildsystems/vcpkg.cmake" `
    "-DVCPKG_TARGET_TRIPLET=x64-windows-static-md" `
    "-DVCPKG_OVERLAY_PORTS=$($CommonLib.Replace('\','/'))/cmake/ports" `
    "-DCOMMONLIB_DIR=$($CommonLib.Replace('\','/'))"
if ($LASTEXITCODE) { throw "cmake configure falhou" }
cmake --build $BuildDir --config Release --target UnravelingMagic
if ($LASTEXITCODE) { throw "compilacao falhou" }
$dll = Join-Path $BuildDir "Release\UnravelingMagic.dll"
New-Item -ItemType Directory -Force $OutDir | Out-Null
Copy-Item $dll $OutDir -Force
"OK -> $(Join-Path (Resolve-Path $OutDir) 'UnravelingMagic.dll')"
