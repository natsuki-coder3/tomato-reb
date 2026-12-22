$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    python prepare_mpv.py
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao preparar o mpv' }
    npm.cmd ci --cache .npm-cache
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao instalar dependências' }
    npm.cmd run tauri -- build
    if ($LASTEXITCODE -ne 0) { throw 'Falha na compilação do YumePlayer' }
    New-Item -ItemType Directory -Force artifacts | Out-Null
    Copy-Item src-tauri\target\release\yumeplayer-desktop.exe artifacts\YumePlayer.exe -Force
    New-Item -ItemType Directory -Force artifacts\resources | Out-Null
    Copy-Item src-tauri\resources\* artifacts\resources -Force
    Copy-Item src-tauri\target\release\bundle\nsis\*.exe artifacts -Force
    Get-ChildItem artifacts -Filter *.exe | Get-FileHash -Algorithm SHA256
} finally { Pop-Location }
