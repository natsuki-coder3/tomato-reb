# YumePlayer Desktop

**O paraíso é do outro lado do mar.**

Aplicativo Windows do YumePlayer, com catálogo em português, reprodução nativa e a identidade visual roxa da versão iOS.

## Instalação

Abra o instalador `YumePlayer Desktop_*_x64-setup.exe` na pasta `artifacts`, quando produzido pelo build. A alternativa portátil é abrir `artifacts/YumePlayer.exe`, mantendo a pasta `artifacts/resources` ao lado do executável.

O aplicativo usa Microsoft Edge WebView2 para a interface e mpv para vídeo, áudio e legendas. O instalador inclui o motor de reprodução.

## Desenvolvimento no Windows

Requisitos:

- Windows 10 ou 11 de 64 bits, com Microsoft Edge WebView2 Runtime.
- Rust estável com a toolchain MSVC, Windows SDK e Visual Studio Build Tools (Desktop development with C++), incluindo o runtime redistribuível x64 do Visual C++ 14.44 ou mais recente.
- Node.js 22 ou posterior, npm e Python 3.11 ou posterior.
- Conexão de rede para obter as dependências e o mpv.

Na pasta `desktop`, execute:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
```

O script prepara o mpv e copia as DLLs redistribuíveis x64 da instalação do Visual Studio para a pasta do motor. Depois instala as dependências registradas no lockfile, compila o frontend e backend, gera o instalador NSIS e copia os artefatos com seus hashes SHA-256. A saída original do Tauri permanece em `src-tauri/target/release`.

Para desenvolver e executar verificações:

```powershell
python prepare_mpv.py
npm.cmd ci
npm.cmd run build
npm.cmd test
npm.cmd run tauri -- dev
```

Os testes unitários utilizam metadados de catálogo e temporadas capturados do projeto iOS, com campos de mídia removidos. Há também um teste da aplicação compilada com `node tests/desktop-qa.mjs` que usa a janela real e o HLS de teste da Apple.

## Navegação

| Tecla | Ação |
| --- | --- |
| Ctrl + K | Abrir busca |
| Espaço | Pausar ou retomar |
| ← / → | Retroceder ou avançar 10 segundos |
| F | Alternar tela cheia |
| P | Alternar Picture-in-Picture |
| Esc | Voltar ou fechar o menu |

Favoritos, progresso e ajustes são salvos no armazenamento local do perfil do aplicativo. A reprodução resolve a URL do episódio quando aberta e, em caso de erro, pode solicitar a URL novamente.

## Estrutura

```text
desktop/
  src/                  Interface TypeScript, navegação, modelos e persistência
  public/               Ícone original do YumePlayer iOS
  src-tauri/src/        Catálogo HTTP, player mpv e descoberta/controle DLNA
  src-tauri/resources/  Motor de vídeo e proveniência da distribuição
  tests/                Testes de modelos, persistência e integração desktop
  build.ps1             Compilação e distribuição automatizadas
  prepare_mpv.py        Preparação do motor de vídeo
```

## Origem e componentes

- [Tauri 2](https://v2.tauri.app/), [Rust](https://www.rust-lang.org/), [TypeScript](https://www.typescriptlang.org/) e [Vite](https://vite.dev/).
- [mpv](https://mpv.io/), execução nativa via IPC e janela Win32. Consulte `src-tauri/resources/mpv-provenance.json` para a versão, arquivo, hash e código-fonte do binário utilizado.
- [Visual C++ Redistributable](https://learn.microsoft.com/en-us/cpp/windows/redistributing-visual-cpp-files/), DLLs x64 colocadas junto ao `mpv.exe`. A versão e os hashes estão em `src-tauri/resources/msvc-runtime-provenance.json`.
- [UPnP AVTransport](https://upnp.org/specs/av/UPnP-av-AVTransport-v1-Service.pdf) para transmissão de URI de episódio a dispositivos compatíveis.

As pastas `ios`, `ios-api`, `ios-player` e o checkout iOS de desenvolvimento são referências de origem.
