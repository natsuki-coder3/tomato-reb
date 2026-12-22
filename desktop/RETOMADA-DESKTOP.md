# YumePlayer Desktop — checkpoint de desenvolvimento

**Atualização de 21/12/2026.** A falha principal descrita no checkpoint foi corrigida. O instalador NSIS e o executável portátil estão em `artifacts`, com build e instalação verificados. O QA da versão instalada passou em 12/12 grupos e o QA portátil passou em 9/9, incluindo reabertura rápida e encerramento do mpv. Consulte `RELATORIO-TECNICO.md` para os diagnósticos, hashes e testes pendentes em dispositivo físico. O restante deste documento conserva o estado histórico de 20/12/2026.

Data: 20/12/2026. O usuário pediu este checkpoint porque o contexto estava perto do limite. Retomar o desenvolvimento seguindo o pedido original da versão oficial Windows.

**O paraíso é do outro lado do mar.**

## Estado atual

- Projeto desktop independente em `C:\Users\Migue\Downloads\iOS tomato\desktop`.
- O YumePlayer iOS foi criado pelo usuário. Usar o projeto dele como fonte de verdade. O checkout iOS mais recente está em `analysis/aot-build`, branch `operation-stability`, commit base `7e9d8f3` com alterações locais importantes, incluindo identidade roxa, ícone original, busca por gênero, favoritos, histórico, PiP e player AVKit.
- As pastas iOS da raiz e o checkout `analysis/aot-build` permanecem intactos. Não fazer reset, stash, clean nem sobrescrever arquivos iOS.
- Desktop implementado em Rust + Tauri 2 + TypeScript + CSS, sem Electron. A UI já funciona com a API real, com a identidade visual roxa e Liquid Glass adaptado, ícone original e layout responsivo.
- O mpv oficial 0.42.0 foi baixado, com distribuição x64, licenças e proveniência em `src-tauri/resources`. O motor é um processo nativo com janela filha Win32, IPC JSON e aceleração por D3D11. O projeto possui descoberta DLNA e comandos AVTransport reais.
- O executável de release foi compilado com sucesso. O instalador NSIS chegou a produzir um arquivo, porém o comando de bundle retornou erro de compartilhamento do arquivo (Windows `os error 32`). O QA foi iniciado enquanto o bundler ainda estava usando o mesmo executável. Encerrar o QA antes de refazer o bundle.

## Arquivos e artefatos

| Arquivo | Descrição |
| --- | --- |
| `src/main.ts` | Shell, navegação, Home, catálogo, filtros, detalhes, histórico, favoritos, configurações, player, PiP, DLNA |
| `src/model.ts` | Modelos, títulos, URLs, faixas, temporadas e formatação |
| `src/store.ts` | Persistência de favoritos, progresso e configurações |
| `src/style.css` | Interface escura, vidro com desfoque, reflexos, iluminação dinâmica, transições e responsividade |
| `src-tauri/src/catalog.rs` | Cliente HTTP dos endpoints observados no iOS. HTTPS, parâmetros e respostas assíncronas |
| `src-tauri/src/player.rs` | Criação da superfície HWND, processo mpv, named pipe, controle, status, variantes HLS, PiP e job object |
| `src-tauri/src/cast.rs` | SSDP, descritor UPnP, SOAP, reprodução remota e consulta de estado |
| `src-tauri/src/main.rs` | Entrada Tauri, comandos IPC, limpeza ao destruir a janela |
| `prepare_mpv.py` | Baixa mpv v0.42.0 fixado por SHA-256, extrai o executável/DLLs e inclui licenças |
| `build.ps1` | Instala dependências, prepara motor, compila e copia os artefatos finais |
| `tests/model.test.mjs` | Testes unitários dos modelos e persistência com fixtures derivadas do iOS |
| `tests/desktop-qa.mjs` | Teste do aplicativo real via WebView2/CDP, com capturas PNG e resultados JSON |
| `README.md` | Instruções de compilação/uso |
| `RELATORIO-TECNICO.md` | Arquitetura, referência iOS, decisões, comparação e validação |

Artefatos existentes, **ainda não usar como distribuição final**:

- `src-tauri/target/release/yumeplayer-desktop.exe` (13.107.200 bytes), compilação release concluída.
- `src-tauri/target/release/bundle/nsis/YumePlayer Desktop_1.0.0_x64-setup.exe` (25.301.383 bytes), resultado parcial da tentativa de bundle cujo comando retornou erro 32. Regerar e confirmar exit code zero.
- `artifacts/qa/results.json` e capturas de Home, catálogo, busca, detalhes, ajustes, cast, etc. O QA usou perfil de teste separado. Não distribuir perfis QA ou `node_modules`.

O mpv testado é `mpv-v0.42.0-x86_64-pc-windows-msvc.zip`, SHA-256 `8dd69cbab079086765fa5d873c09513b2834b85d146c1301718a757e8c0595ef`. Licenças e origem estão em `src-tauri/resources/mpv-provenance.json`, `mpv-Copyright`, `mpv-LICENSE.GPL`, `mpv-LICENSE.LGPL`.

## Testes realizados

### Confirmados

- `npm.cmd run build` passou repetidamente, incluindo TypeScript e Vite.
- `npm.cmd test`: três testes passaram. Cobertura de temporadas/fixtures reais, filtragem de faixas HTTPS e disponibilidade, favoritos, histórico e ajustes persistentes.
- `cargo check --offline --manifest-path desktop/src-tauri/Cargo.toml` passou para a primeira versão. O build otimizado final também compilou o código Rust com JobObjects, variantes HLS e a integração DLNA.
- `mpv.com --version`, `--gpu-api=help` e `--hwdec=help` confirmaram a versão 0.42.0, D3D11 e métodos de decodificação por hardware.
- O mpv isolado reproduziu cinco segundos do HLS público de demonstração da Apple (`https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8`) com decodificação de vídeo e áudio, exit code 0. Isso confirma o motor e a conexão, mas não a integração HWND.
- `analysis/home_contract_probe.py` confirmou o contrato real `/home`: 36 lançamentos recentes, 18 populares, 10 Top 10 e 18 novidades. IDs de lançamento são IDs de episódio, e o endpoint de episódio devolve o anime pai distinto.

### QA da janela real

Resultado completo em `artifacts/qa/results.json`:

| Verificação | Resultado |
| --- | --- |
| Home real | PASS, 82 cartões |
| Catálogo e busca | PASS |
| Detalhes, temporadas e favorito | PASS, duas temporadas no título TQQ |
| Página Assistindo | PASS |
| Ajustes persistentes entre páginas | PASS |
| Reprodução HLS nativa pelo aplicativo | FAIL, timeout esperando o progresso |
| PiP e tela cheia | FAIL, timeout esperando estado PiP |
| Descoberta DLNA | PASS para abertura/resultado da tela de descoberta, não prova de transmissão em TV |
| Fechamento do player | FAIL, timeout esperando retornar para Ajustes |

Captura de detalhes mostrou as imagens fornecidas pela API e sinopse reais. A captura de Home foi feita cedo, antes do carregamento das capas. O teste foi atualizado para esperar uma imagem carregar e registrar screenshots em falha. Ainda não foi executado com essas alterações.

## Próximo passo prioritário — resolver player integrado

O motivo raiz do timeout ainda **não foi identificado**. Não afirmar que o mpv interno foi validado. O motor isolado funciona, então é necessário investigar o elo Tauri/Win32/IPC. Durante o QA, o processo mpv não estava presente quando consultado após o início do teste. Também houve navegação inesperada para um detalhe de Dragon Ball no meio do QA, portanto não presumir ausência de interação manual na janela visível. Testar novamente de maneira isolada.

1. Rodar `node desktop/tests/desktop-qa.mjs --player-only` na raiz do workspace. O teste foi atualizado imediatamente antes do checkpoint para iniciar um perfil isolado por execução, registrar o texto de `#player-notice`, capturar toast/screenshots de erros e isolar playback, PiP, tela cheia e DLNA. Resultados em `desktop/artifacts/qa-player`. O lançamento gráfico e a conexão pública exigem aprovação de escalada do sandbox conforme as regras do ambiente. O usuário já autorizou esse tipo de teste e o prefixo correspondente.
2. Verificar a mensagem específica do `player_open` e o status do processo. Se necessário, registrar logs locais temporários do mpv sem expor URLs de sessão ou credenciais. Inspecionar `attach_job`, `CreateWindowExW` e a inicialização de named pipe. Possíveis hipóteses, ainda sem prova: criação de HWND em thread incorreta, falha de `AssignProcessToJobObject` em job aninhado do ambiente, mpv saindo por parâmetros ou IPC não aberto, ou interação concorrente no QA. Se o job object for recusado apenas em determinado ambiente, avaliar fallback com encerramento explícito e garantir limpeza do processo. Não mascarar erros reais.
3. Verificar que a superfície de vídeo aparece na janela (CDP captura somente a WebView, então uma captura da janela Win32 é necessária para confirmar vídeo). Testar posição do vídeo avançando, áudio, pausa, seek, volume e velocidade. Testar variantes HLS através de `edition-list` e `current-edition`, legendas e faixas de áudio. Validar aceleração efetiva pelo campo `hwdec-current`, e não apenas disponibilidade do hardware.
4. Validar retry de conexão, encerramento da reprodução anterior, mudança de faixa e reabertura da URL sem perder progresso. Revisar sessão do player e garantir que callbacks antigos não sobrescrevam o histórico. Confirmar progresso após reabrir o aplicativo, início em posição salva, gravação ao fechar e troca/avanço de episódio.
5. Validar PiP real. O código altera a superfície nativa para janela top-level always-on-top e devolve à janela principal. Confirmar que o mpv redimensiona corretamente, que a janela flutuante permanece visível ao usar outras aplicações e que o retorno e encerramento liberam o processo.
6. Testar fullscreen, atalhos, resize em vários tamanhos, navegação rápida, espera de capas, foco, cliques, estados de loading e erro. Verificar processos mpv e WebView2 antes/depois de repetir abertura/fechamento. Não deixar processos órfãos.
7. DLNA: a descoberta SSDP e SOAP já estão implementados. Confirmar o comportamento com uma TV compatível na mesma rede quando houver dispositivo disponível. Verificar `SetAVTransportURI`, `Play`, `Pause`, `Seek`, `Stop` e consultas de estado/tempo. Usar conteúdo autorizado. O objetivo é enviar somente a URI da mídia, jamais espelhar a tela. Avaliar Google Cast somente se houver implementação real adicional, sem anunciar compatibilidade fictícia.

## Compilar, validar e empacotar

O PC tem Node/npm, Rust MSVC e ferramentas Windows funcionais. Rustfmt e dependências foram baixados. O primeiro build de release foi lento por compilar todas as dependências. Builds seguintes reaproveitam o cache e foram bem mais rápidos. Antes de empacotar, garantir que nenhum processo `yumeplayer-desktop` esteja usando o binário alvo. O primeiro bundle falhou justamente após iniciar QA em paralelo. O processo QA já encerrou antes deste checkpoint.

No PowerShell da raiz do workspace, todos os comandos devem ser prefixados por `rtk` conforme `C:\Users\Migue\.codex\RTK.md`. Usar `npm.cmd` porque `npm.ps1` é bloqueado pelas políticas do computador.

```powershell
rtk proxy cargo fmt --manifest-path desktop/src-tauri/Cargo.toml
rtk proxy cargo check --offline --manifest-path desktop/src-tauri/Cargo.toml
```

Dentro de `desktop`:

```powershell
rtk proxy npm.cmd test
rtk proxy npm.cmd run build
rtk proxy npm.cmd run tauri -- build
```

Para testar a build concluída, a partir da raiz:

```powershell
rtk proxy node desktop/tests/desktop-qa.mjs --player-only
rtk proxy node desktop/tests/desktop-qa.mjs
```

Na retomada, corrigir a integração antes de marcar a entrega como completa. Repetir o QA integral após o player passar. Se falhar, investigar e corrigir, sem trocar por player HTML ou abrir navegador.

Depois de todas as verificações:

```powershell
rtk proxy powershell -NoProfile -ExecutionPolicy Bypass -File desktop/build.ps1
```

O script copia o executável para `desktop/artifacts/YumePlayer.exe`, a pasta `resources` com mpv e o instalador NSIS para `desktop/artifacts`. Confirmar que o build termina com exit code 0, instalar em um diretório de teste, verificar os arquivos incluídos e abrir a aplicação instalada. Conferir os SHA-256, inserir resultados finais em `RELATORIO-TECNICO.md` e finalizar README. Avaliar requisitos de distribuição de componentes de terceiros e assinatura antes de publicação pública. Nenhum upload ou publicação foi realizado nesta sessão.

## Regras de retomada

- O usuário pediu aplicação oficial do próprio YumePlayer, funcional e fiel ao iOS, não protótipo. Persistir até a reprodução e a distribuição estarem verificadas.
- Não modificar o iOS e não tocar em arquivos pessoais da raiz, APKs, MP4 ou checkpoints existentes.
- Manter o nome **YumePlayer Desktop**, o ícone original e a frase oficial.
- O usuário prefere ação e mensagens diretas, sem ficar repetindo avisos ou dramatizando limitações. Ser transparente sobre resultados de testes e corrigir o que estiver pendente.
- Não publicar nem enviar artefatos externamente sem autorização explícita.
