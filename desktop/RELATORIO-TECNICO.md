# Relatório técnico — YumePlayer Desktop

## Referência iOS

Foram identificados dois estados do projeto. A raiz contém o primeiro aplicativo SwiftUI, com cliente Tomato/AniList, catálogo AnimeFire e player AVKit. O checkout `analysis/aot-build`, branch `operation-stability`, contém a evolução do YumePlayer, incluindo alterações locais de mais recente desenvolvimento. A aplicação desktop adota os contratos funcionais desse checkout e reutiliza `ios/Assets.xcassets/AppIcon.appiconset/AppIcon.png` diretamente dele.

| Referência iOS | Correspondência no desktop |
| --- | --- |
| `AppShell.swift` | Navegação persistente entre Início, Catálogo, Busca, Assistindo, Favoritos e Ajustes |
| `AnimeFireCatalog.swift`, `FireHomeModel.swift` | Home, carrosséis reais, cartões de progresso, catálogo e detalhes |
| `FireSearchQuery.swift` | Busca paginada com texto, gênero, alias TQQ e identificação da solicitação |
| `FireSeries.swift` | Ordenação, grupos de temporada e relações entre títulos |
| `FavoriteStore.swift`, `WatchingStore.swift`, `WatchingPlaybackCoordinator.swift` | Biblioteca local, progresso, retomada e proteção contra resultados obsoletos |
| `TomatoVideoPlayer.swift`, `PlaybackOrientation.swift` | Player nativo, monitoramento, troca de faixas, reabertura de URL, tela cheia, PiP e fechamento |
| `AccountScreen.swift` | Preferência persistente de tela cheia e ajustes de reprodução |
| `TomatoPersonalApp.swift` | Entrada, identidade e stream público Apple para diagnóstico de reprodução |
| `TomatoAPI.swift`, `Feed.swift`, `Categories.swift`, `AniListAPI.swift` | Clientes e interfaces anteriores à integração AnimeFire; a navegação publicada utiliza AnimeFire |

O projeto preserva a estrutura iOS de origem. Os testes desktop são inspirados na cobertura iOS para paginação, temporadas, favoritos e histórico.

## Arquitetura e decisões

Rust/Tauri 2 nativo oferece a janela, comandos IPC e o cliente HTTPS. A interface usa TypeScript e CSS, com renderização do catálogo independente da execução do vídeo. O backend contém módulos separados para catálogo, reprodução e transmissão.

O motor avaliado e adotado é o mpv oficial 0.42.0, cuja distribuição Windows oferece Direct3D 11. libmpv permite renderização mais integrada e acesso direto ao cliente, mas exige acertar dependências binárias e APIs de renderização/interop específicas do sistema. O processo mpv independente usa sua interface JSON IPC por named pipe e superfície HWND interna. O desenho permite controlar o vídeo sem depender da decodificação da WebView. VLC/libVLC também seria uma opção, com outra interface de embedding e distribuição de componentes. A implementação evita dependência de Electron e o navegador externo.

As URLs de navegação são montadas no backend para o host HTTPS que consta de `FireRequestURL`. O wrapper aceita somente identificadores de catálogo e parâmetros de busca que correspondem ao contrato observado. A reprodução exige HTTPS, ignora faixas marcadas offline e evita persistir URLs de sessão. O cliente HTTP utiliza TLS e não segue redirecionamentos do catálogo. A transmissão local só aceita dispositivos descobertos via SSDP, valida o endereço do descritor e usa SOAP AVTransport.

## Identidade visual

Paleta extraída do iOS: preto `#101010`, cartão `#1B1B1B` e roxo `#A02DF5`. A superfície de vidro utiliza transparência composta, desfoque com saturação, reflexos especulares nas bordas, iluminação interna e cores derivadas do conteúdo. A navegação permanece flutuante lateralmente e se compacta em janelas estreitas. Imagens de capa e fundo vêm do próprio catálogo. O CSS respeita `prefers-reduced-motion` e mantém foco visível.

## Comparação funcional

| Funcionalidade | iOS de referência | Desktop |
| --- | --- | --- |
| Home e carrosséis | API `/home` | API `/home`, catálogo completo |
| Busca e gêneros | `/animes`, `/animes/pesquisar` | Mesmos endpoints e paginação |
| Detalhes e episódios | `/anime/{id}` | Temporadas, sinopse, gêneros, episódios e relações |
| Favoritos | UserDefaults | Armazenamento local persistente |
| Histórico e continuar assistindo | WatchingStore | Biblioteca local, progresso por anime e episódio |
| Reprodução | AVPlayer/AVKit | mpv nativo com seleção de versões de áudio |
| Tela cheia e PiP | AVPlayerViewController | Janela nativa e superfície Win32 reposicionável |
| Áudio, legendas e qualidade | Disponíveis conforme mídia | Tracks e variantes HLS disponibilizadas pelo mpv |
| Próximo episódio | Ordenação e avanço | Ordenação e avanço automático configurável |
| Ajustes | UserDefaults | Tela cheia, volume, velocidade, avanço automático |
| Transmissão | Recursos do sistema AVKit | Descoberta DLNA, envio de URI e comandos AVTransport |
| Interface | SwiftUI, Liquid Glass do sistema | Adaptação para mouse, teclado, janela redimensionável |

## Validação

- Testes unitários TypeScript a partir de metadados de catálogo e episódios.
- Checagem de tipos TypeScript e build Vite.
- Checagem Rust Cargo.
- Confirmação do executável mpv oficial, APIs D3D11 e métodos de aceleração disponíveis.
- Reprodução de cinco segundos do vídeo HLS público de demonstração da Apple, com vídeo e áudio decodificados pelo mpv.
- O teste `tests/desktop-qa.mjs` registra resultados e capturas da aplicação de distribuição em `artifacts/qa`.

### Diagnóstico da reprodução integrada (21/12/2026)

O primeiro QA da retomada reproduziu o timeout ao abrir o HLS público. O log do mpv e o evento de falha 1000 do Windows localizaram a interrupção na inicialização do shaderc em D3D11, com exceção `0xc0000005` no `MSVCP140.dll` 14.11.25325.0 do sistema. O renderizador alternativo também apresentou a mesma exceção. A inclusão das DLLs redistribuíveis do Visual Studio 2022 (14.44.35112, `MSVCP140.dll` 14.44.35211.0) junto ao executável do mpv eliminou a falha no QA isolado. A reprodução avançou, os controles de pausa e seek funcionaram e foi reportado `d3d11va`.

O QA integral seguinte mostrou outro comportamento, uma consulta IPC que expirava durante a inicialização, embora o motor continuasse decodificando. O cliente agora agrupa as consultas de status, tolera falhas transitórias durante o carregamento e diferencia o encerramento do processo de um atraso. O perfil leve do mpv foi adotado para reduzir o custo do renderizador após os avisos de underrun de áudio no Intel HD Graphics 610. O build passou a preparar automaticamente o runtime x64 local e registrar hashes de cada DLL.

O runtime local mantém o sistema intacto, mas a distribuição futura deve acompanhar as atualizações do redistribuível e os termos aplicáveis do Visual Studio. A documentação oficial da Microsoft descreve a distribuição local e os requisitos de manutenção.

### Resultado do pacote Windows 1.0.0

Build Tauri de distribuição concluído com código de saída 0. O NSIS instalou silenciosamente a aplicação em `artifacts/install-qa`, também com código de saída 0, e incluiu os 19 arquivos de recursos. Os hashes dos recursos instalados coincidem com os da versão portátil. Os executáveis de ambos os formatos têm 13.122.048 bytes e diferem apenas nos três bytes do marcador de tipo de bundle do Tauri (`UNK`/`NSS`).

| Verificação final | Resultado |
| --- | --- |
| Testes TypeScript | 3/3 passaram |
| QA da aplicação instalada | 12/12 grupos passaram |
| QA do player portátil, com reabertura rápida | 9/9 grupos passaram |
| Home real e catálogo | 82 cartões na Home, busca e detalhes com duas temporadas |
| Reprodução HLS pública | Avanço, pausa, seek, vídeo e legenda visíveis na janela nativa |
| Motor e áudio | `d3d11va` confirmado na reprodução inicial e WASAPI inicializado |
| Qualidade | Troca de variante HLS durante a reprodução, preservando aproximadamente a posição |
| Controles | Volume, velocidade, faixa de legenda e tela cheia verificados pelo estado do motor e do sistema |
| PiP | Vídeo visível na janela flutuante, com retorno à janela principal |
| Área útil | 1366 × 705 px em uma área disponível de 1366 × 728 px, controles visíveis |
| Encerramento/reabertura | Um único processo mpv durante a reprodução reaberta e zero após o encerramento |
| DLNA | Descoberta e interface verificadas; reprodução em uma TV requer validação física |

Evidências automatizadas: `artifacts/qa-installed/results.json`, `artifacts/qa-portable/results.json`, `native-player.png` e `native-pip.png` nas respectivas pastas. Os testes de biblioteca local cobrem a restauração de progresso e a troca de episódio. A reprodução na demonstração pública é excluída do histórico; a retomada de um episódio real após reiniciar o aplicativo e a transmissão para uma televisão física ainda precisam de validação com conteúdo autorizado. O áudio foi inicializado pelo motor e os controles foram verificados, sem avaliação auditiva manual. Não há teste prolongado de memória ou cobertura de todos os modelos de Windows.

| Artefato em `artifacts` | SHA-256 |
| --- | --- |
| `YumePlayer Desktop_1.0.0_x64-setup.exe` | `f6c17965c658f6d8b79136ee2880384b03da7d82ff1a849971bc97bf9296c5e2` |
| `YumePlayer.exe` | `08d4f3e3f470b5f4467c3c53ca11bd0571279da9a7aab46d639e9ca3d95f9a98` |
| Executável extraído do NSIS | `832844178b3d44f8475e4938407968a60cd50bc22aa7aac03d6208f0cd63c871` |

Os arquivos são builds locais sem assinatura de distribuição. Avaliar as obrigações de redistribuição do mpv e do Visual C++ e a assinatura de código antes de uma publicação externa.

## Referências técnicas

- [Tauri 2: comandos e integração com Rust](https://v2.tauri.app/develop/calling-rust/)
- [Tauri 2: instaladores Windows](https://v2.tauri.app/distribute/windows-installer/)
- [Manual mpv: IPC, variantes HLS, decodificação e opções](https://mpv.io/manual/stable/)
- [mpv: distribuição oficial](https://mpv.io/installation/)
- [UPnP AVTransport: especificação](https://upnp.org/specs/av/UPnP-av-AVTransport-v1-Service.pdf)
- [Microsoft: distribuição dos componentes Visual C++](https://learn.microsoft.com/en-us/cpp/windows/redistributing-visual-cpp-files/)
