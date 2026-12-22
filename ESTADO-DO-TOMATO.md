# Tomato para iOS — histórico e ponto de retomada

Atualizado em 13/12/2026. Pasta local `C:\Users\Migue\Downloads\iOS tomato`. Repositório [natsuki-coder3/tomato-reb](https://github.com/natsuki-coder3/tomato-reb).

## Leia primeiro

**A pré-release de catálogo v0.3.0-catalogo.1 está publicada.** O IPA abre na aba Catálogo e oferece busca, temporadas, episódios e escolha de faixa no AVPlayer. Em 13/12/2026, a API informou 3.497 títulos em 117 páginas de até 30 itens. As consultas de verificação incluíram as páginas 1, 2 e 117. [Baixar IPA sem assinatura](https://github.com/natsuki-coder3/tomato-reb/releases/download/v0.3.0-catalogo.1/Tomato-AnimeFire-Catalogo-unsigned.ipa).

O objetivo é escolher **anime → temporada → episódio** e assistir dentro do Tomato no iPhone, gratuitamente, de preferência em português do Brasil. O usuário descartou TV ao vivo, redirecionamento ao YouTube, Safari e uma interface que apenas aponta onde assistir.

**Primeiro episódio remoto confirmado no iPhone.** O usuário confirmou que Attack on Titan T1 E1 rodou dentro do Tomato com a pré-release v0.2.0-aot-test.1. O app obteve a faixa identificada como dublada pela API do AnimeFire e a abriu no AVPlayer.

**Teste no iPhone:** o usuário confirmou que os animes testados rodaram e autorizou integrar o catálogo AnimeFire ao app principal. A confirmação não detalhou individualmente as faixas de áudio e legenda.

## 1. O que roda hoje e onde

| Local | Estado |
|---|---|
| iPhone do usuário | Reprodução confirmada de MP4 local e de Attack on Titan T1 E1 remoto no Tomato. |
| [Pré-release v0.3.0-catalogo.1](https://github.com/natsuki-coder3/tomato-reb/releases/tag/v0.3.0-catalogo.1) | Branch `test/animefire-catalog-01`, commit `0907a11743d708a8cdd4abeef0a36e658774b3ee`. O [build no macOS](https://github.com/natsuki-coder3/tomato-reb/actions/runs/49104729730) passou. O IPA baixado da pré-release tem o mesmo SHA-256 que o artefato verificado no build, `a3cda754ec1f501e407dc82a06b99ab11ad1becf7d19c9ec16f1294642635250`. |
| [Release v0.2.0-player-test](https://github.com/natsuki-coder3/tomato-reb/releases/tag/v0.2.0-player-test) | [IPA sem assinatura](https://github.com/natsuki-coder3/tomato-reb/releases/download/v0.2.0-player-test/TomatoPlayerTest-unsigned.ipa) com seletor de Arquivos e amostra HLS da Apple. Exige assinatura para instalação. |
| GitHub, branch `test/player-ipa` | Commit `c7bd393d3889a82231d1cda2446fba127633befd`. [Build do GitHub Actions](https://github.com/natsuki-coder3/tomato-reb/actions/runs/49069282380) concluído com `player_test=true`. |
| `main` | Última referência conferida na publicação: `dc2b6bae79e40c0b6d81c43a80f8c1518dee5327`. Não recebeu a branch de teste. Conferir novamente antes de publicar. |
| Pasta de trabalho | Contém mudanças locais de busca, player, navegação e arquivos do usuário. O menu de canais veio **depois** da publicação. A integração de teste com AnimeFire está na branch test/aot-player-01. |
| `analysis/check_vod_pt.py` | Diagnóstico local de catálogo e reprodução por intervalos. Está fora do controle de versão. Não será recuperado por um clone do GitHub. |

O IPA em `ios/build/unsigned/TomatoPlayerTest-unsigned.ipa` tem 102.337 bytes. SHA-256 verificado na publicação: `0c50b949724d2e3247ccddfdf8715544b5dccc3eae69ed1e48d73beb5ad6c9d3`. O pacote passou na verificação de integridade ZIP e contém executável arm64 para iPhoneOS, sem assinatura, perfil de provisionamento ou vídeo embutido. Identificador do teste: `local.tomato.personal.playertest`. O app normal continua separado.

## 2. Pesquisa sob demanda — resultado mais importante

O [Internet Archive](https://archive.org/) disponibilizou metadados e arquivos por episódio. Fiz consultas públicas sem login. O catálogo é formado por uploads de terceiros. O nome de uma coleção, a resolução do arquivo e a disponibilidade técnica não comprovam qualidade original, idioma ou autorização de distribuição.

| Coleção consultada | Inventário | Arquivos efetivamente testados | Resultado |
|---|---|---|---|
| [Pokémon S01](https://archive.org/details/1997-pokemon-s-01) | 82 arquivos derivados `.ia.mp4`, numeração E01 a E82 conferida | E01 e E02, cerca de 20min37s cada | 1920×1080. Início e 10min18s em ambos |
| [Naruto](https://archive.org/details/naruto-completo-pt-br) | 172 derivados, 149 números distintos reconhecidos entre 1 e 150. Há duplicatas e lacunas | 001, “Surge Naruto Uzumaki!”, e 002, “Meu nome é Konohamaru!” | 854×480. Início e 11min48s no primeiro, início e 11min46s no segundo |
| Dragon Ball Z [T2](https://archive.org/details/1989-dragon-ball-z-s-02), [T3](https://archive.org/details/1989-dragon-ball-z-s-03), [T4](https://archive.org/details/1989-dragon-ball-z-s-04), [T5](https://archive.org/details/1989-dragon-ball-z-s-05) | 35 + 33 + 32 + 26 = 126 arquivos com numeração contínua dentro dessas quatro temporadas | T2 E01, cerca de 24min43s | 640×480. Início e 12min21s |
| Morevna [E03](https://archive.org/details/morevna-ep.-3-0-2-english) e [E04](https://archive.org/details/morevna-ep.-4-0-2-english) | Duas edições em inglês, cerca de 10min18s e 10min28s | E03 e E04 | 1920×1080. Início e 5min08s no terceiro, início e 5min14s no quarto |

Os sete arquivos tinham H.264 e AAC. Foram decodificados quatro segundos no início e outros quatro perto do meio de cada um. Os trechos produziram quadros de vídeo diferentes e áudio. Esses testes não equivalem a assistir aos episódios completos, validar legendas, ouvir a dublagem ou arrastar a barra no iPhone. Pokémon e Dragon Ball Z estavam identificados como dublados em PT-BR e Naruto como PT-BR nos metadados. Não confirmei o idioma de ouvido.

Não encontrei comprovação de autorização para incluir as coleções comerciais em uma distribuição pública. Para Morevna, consultar a [página oficial do episódio 3](https://morevnaproject.org/anime/episode-3/), o [projeto](https://morevnaproject.org/anime/) e a [licença CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). As duas edições em inglês consultadas indicam essa licença. Conservar créditos do projeto e da dublagem, fonte, licença e indicação de alterações. Conferir a edição exata e as condições do hospedeiro antes de publicar.

### Como repetir o teste no Windows

Usar PowerShell na raiz do projeto. O arquivo de instruções do ambiente exige prefixo `rtk`. O diagnóstico usa Python 3, um pacote de certificados confiáveis (`certifi` ou a cópia do pip), FFmpeg no PATH e acesso à rede.

```powershell
rtk proxy python analysis/check_vod_pt.py catalog:1997-pokemon-s-01 catalog:naruto-completo-pt-br
rtk proxy python analysis/check_vod_pt.py catalog:1989-dragon-ball-z-s-02 catalog:1989-dragon-ball-z-s-03 catalog:1989-dragon-ball-z-s-04 catalog:1989-dragon-ball-z-s-05
rtk proxy python analysis/check_vod_pt.py episode:morevna-ep.-3-0-2-english:1 episode:morevna-ep.-4-0-2-english:1
rtk proxy python analysis/check_vod_pt.py episode:1997-pokemon-s-01:1 episode:1997-pokemon-s-01:2
rtk proxy python analysis/check_vod_pt.py episode:naruto-completo-pt-br:1 episode:naruto-completo-pt-br:2 episode:1989-dragon-ball-z-s-02:1
```

- `catalog:` lê os metadados e conta os derivados. `episode:` seleciona a posição do arquivo a partir de 1, exceto em Naruto, onde o script compara o número no nome. Cada coleção de Morevna contém um único episódio, por isso ambas usam posição 1. Para o app, extrair temporada e episódio do nome e eliminar duplicatas, sem depender da posição.
- O FFmpeg e o Python padrão desta máquina rejeitaram alguns certificados. O script usa a cadeia de confiança do certifi para validar HTTPS e entrega intervalos de bytes ao FFmpeg por um servidor temporário em `127.0.0.1`. O servidor termina com o teste. Não desativamos TLS. O script não salva os episódios. Não transportar esse servidor para o iPhone.
- O script imprime duração, ponto da amostra, contagem de quadros e pacotes de áudio, resumo dos quadros e codecs. Verificar contagens positivas e resumos diferentes. A contagem de arquivos do catálogo sozinha não prova reprodução.
- Para recriar o teste em outra máquina, preservar `analysis/check_vod_pt.py` separadamente. Em um clone limpo ele pode estar ausente.

## 3. Histórico técnico e decisões

### Tomato Android e TomatoSUS

- Comparados `tomatoSUS.apk` 1.4.3 (99) e `tomato.apk` 1.6.1 (105). Mesmo pacote `com.tomatos.clientapp` e mesmo certificado de assinatura. Isso não comprova que o backend aceita um cliente iOS.
- O cliente antigo usa Axios em JavaScript e ponte nativa. O atual delega chamadas a `TomatoApiModule` e `ApiSession`. Foi identificado o feed `GET /v2/animes/feed`, com versão em `x-app` e lista em `data`.
- Testes anônimos: categorias HTTP 200, feed HTTP 403 com `authentication failed`, busca HTTP 403. A rota de streaming do Android depende da sessão. O fluxo autorizado de autenticação e vídeo no iOS segue sem validação.
- Evidências locais em `analysis/FEED-TOMATOSUS.md`, `analysis/FEED-403.md` e `analysis/PLAYER.md`. Não colocar credenciais ou tokens no código ou nos relatórios.

### AnimeTown, AniList e Reelgood

- [AnimeTown Android](https://github.com/theanimetown/animetown-android): análise estática do APK 1.3.1 em Flutter, com certificado Android Debug. A biblioteca `libapp.so` referencia AniList GraphQL para metadados e outros serviços para reprodução. O repositório consultado trazia README e releases, sem código-fonte completo do player. Não foi comprovada uma fonte reutilizável para iOS.
- [AniList](https://anilist.co/): catálogo, capas, títulos, sinopses e contagem de episódios. A busca local usa variáveis GraphQL, até 20 resultados, filtro adulto desligado, tempo limite, erro e nova tentativa. O pedido direto ao GraphQL retornou 403 no Windows. Falta validar a busca no iPhone. O link externo foi removido.
- [Reelgood](https://reelgood.com/us/tv/genre/anime/on-hulu?filter-sort=2): o filtro consultado é dos Estados Unidos. A API com `x-api-key` é voltada a disponibilidade e metadados. O S3 serve para análise e histórico. Nenhum deles forneceu o episódio para AVPlayer.
- A entrada de início que abria o YouTube foi retirada. O arquivo local `FreeAnimeScreen.swift` ainda existe. Não reativar esse atalho como fonte de episódios.

### Player e publicação anterior

- Arquivo local do usuário `Rick Astley Never Gonna Give You Up.mp4`: 481.485.035 bytes, 213,09 s, H.264 3840×2160 a 25 fps, AAC estéreo. FFmpeg decodificou trechos e depois o arquivo inteiro, 5.326 quadros, sem erros. O vídeo não foi incluído no Git nem no IPA.
- A [amostra HLS da Apple](https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8) passou em cinco segundos de decodificação no PC.
- O player usa AVPlayerItem, AVPlayer e VideoPlayer. Foram adicionados cancelamento, checagem da instância ativa e limite de 30 s em carregamento contínuo. O seletor de Arquivos mantém acesso ao recurso enquanto o vídeo está em uso. A revisão dos agentes também verificou identidade separada do app e montagem do pacote.
- Arquivos vazios, truncados e inválidos foram rejeitados no teste local com FFprobe. Falta repetir esses cenários no AVPlayer.
- `PLAYER_TEST` abre a tela de teste. Em Debug pode-se usar `--test-player`. A publicação anterior usou clone isolado e somente cinco arquivos do player e do build. A busca AniList e os demais arquivos locais não entraram nessa release.

### Outras fontes investigadas

| Fonte | O que aconteceu |
|---|---|
| [Pluto TV via IPTV-org](https://github.com/iptv-org/iptv) | Naruto Brasil, One Piece BR, Anime e Anime Ação passaram em cinco segundos de vídeo e áudio no PC. São canais ao vivo. O menu ficou somente no código experimental local e está fora do objetivo atual. |
| [Lista VOD da Pluto](https://github.com/OwnerPlugins/pluto-tv-m3u) | Filmes e especiais, incluindo Bleach, Naruto e InuYasha. Links com parâmetros de sessão. Não foi validado um catálogo de temporadas. |
| [Bandplay](https://bandplay.com/tougen-anki) | Página de Tougen Anki acessível em uma tentativa, sem vídeo direto confirmado. |
| [AniFlow](https://github.com/realmichaelstetson/AniFlow-API), [Yenime](https://api.yenime.net/), AnimeEmbed | AniFlow respondeu 403 e depois expirou para Naruto 1 e 2. Os outros testes retornaram 403. Um iframe sozinho não resolve a reprodução nativa. |
| AnimeFire, AnimixPlay, Goyabu | Nos testes iniciais houve falhas de DNS ou HTTP 403. Posteriormente, a API em `api.animefire.one` respondeu às consultas do catálogo. O usuário confirmou a reprodução de Attack on Titan T1 E1 no iPhone. |
| AnimesDigital, AniTube e Animes Online | Páginas de Naruto 1 e 2 identificadas. Os players retornaram páginas, erros 403/404 ou dependiam de iframe. Nenhuma reprodução direta confirmada. |
| Dattebayo BR | Páginas de Super Crooks 1 e 2 com referências MP4. Falhas de TLS, DNS ou HTTP 400 ao tentar reproduzir. |
| [Netflix Open Content](https://opencontent.netflix.com/home) | O master SDR de Sol Levante testado não continha faixa de áudio. |
| [Morevna](https://morevnaproject.org/anime/) | O download oficial passava pelo Gumroad. Depois foram encontrados e testados os MP4 em inglês no Internet Archive. |
| NHK e bases de dados | A playlist consultada das lições de japonês da NHK tinha só áudio. Bases de pesquisa encontradas exigiam acesso ou continham apenas metadados. |

Falhas de rede descrevem esta máquina e este momento. Não demonstram indisponibilidade mundial ou permanente.

## 4. Mapa do código local

| Arquivo | Função |
|---|---|
| `ios/Sources/TomatoPersonalApp.swift` | Entrada do app e PlayerTestScreen. Aqui estão o seletor local, o teste Apple e o menu experimental ao vivo que deve sair da próxima experiência. |
| `ios-player/TomatoVideoPlayer.swift` | Player reutilizável, carregamento, falha e repetição. |
| `ios/Sources/AnimeFireCatalog.swift` | Busca paginada, agrupamento por temporada, episódios e seleção das faixas disponíveis. |
| `ios-api/Sources/TomatoAPI/AniListAPI.swift` | Cliente de metadados. |
| `ios-api/Tests/TomatoAPITests/AniListAPITests.swift` | Testes locais do cliente. |
| `ios/Sources/SearchScreen.swift`, `Screens.swift`, `AppShell.swift` | Busca, telas e navegação. |
| `ios/build-unsigned.sh`, `.github/workflows/ios-build.yml` | Empacotamento e build no macOS. Conferir branch e flag antes de disparar. |
| `ios-player/README.md`, `ios/README.md`, `README.md`, `PLANO-DO-PROJETO.txt` | Documentação prévia com alterações locais. |

No último `git status` havia também `AccountScreen.swift`, `FreeAnimeScreen.swift`, `ios-api/inspect_categories.py`, o MP4 do usuário e uma anotação de reset sem rastreamento. Há mudanças do usuário misturadas às alterações de desenvolvimento. Não descartar o trabalho local. Selecionar arquivos individualmente para o próximo commit. O Git local foi executado por `rtk proxy "C:\Program Files\Git\cmd\git.exe" status --short`. O checkout original estava sem remoto configurado na publicação anterior.

## 5. Validação pendente no aparelho

Com a pré-release do catálogo instalada, testar TQQ T1 E1, alternar entre as versões dublada e legendada, conferir áudio e legendas, pausar, avançar e selecionar outro episódio. Observar se o áudio anterior para ao trocar de episódio. O primeiro piloto de Attack on Titan continua disponível na [pré-release v0.2.0-aot-test.1](https://github.com/natsuki-coder3/tomato-reb/releases/tag/v0.2.0-aot-test.1).

### Plano histórico anterior à integração AnimeFire

1. **Preservar o estado atual.** Conferir Git, branch e diferenças. Salvar este documento e o diagnóstico se for trocar de máquina. Não incluir APKs, MP4, credenciais ou arquivos pessoais no repositório.
2. **Fazer a prova de vídeo sob demanda.** Em PlayerTestScreen tirar a opção ao vivo, manter o seletor local para regressão e oferecer os dois episódios de Morevna. Exibir nome e número corretos. Hoje `TestMedia.title` usa “Bip Bop” para URLs remotas sem título de canal. Generalizar o campo de título.
3. **Resolver o MP4 por metadados.** Para as edições abertas, consultar `https://archive.org/metadata/{identificador}`, selecionar o derivado MP4 adequado e construir a URL em `https://archive.org/download/{identificador}/{arquivo}` com codificação correta. Aceitar apenas HTTPS de origem conhecida. Validar MIME, intervalos de bytes e redirecionamentos de CDN sem abrir o navegador. Nunca gravar URL temporária de sessão como fonte permanente.
4. **Testar no iPhone.** Abrir um episódio, aguardar áudio e imagem, avançar até a metade, voltar, pausar, trocar de episódio, repetir e simular perda de rede. Verificar que o som anterior para e que o app não sai do player. Testar Wi-Fi e rede móvel. Em falha registrar domínio e código do erro do AVPlayer, sem tokens. Manter a validação TLS do iOS.
5. **Modelar catálogo e episódios separadamente.** Vincular série, temporada, número, idioma, duração, origem e licença. Eliminar duplicatas, tratar lacunas, não presumir equivalência entre AniList e nomes de arquivos. Mostrar como reproduzíveis apenas episódios com fonte conferida. Validar áudio PT-BR, legendas e autorização de uso antes de oferecer as séries comerciais.
6. **Integrar na interface principal.** Busca → detalhes → temporada → lista de episódios → player interno. Adicionar progresso por episódio, continuar assistindo e próximo episódio após validar a reprodução. Tratar indisponibilidade com erro e nova tentativa, sem mandar o usuário para outro site.
7. **Validar e publicar quando solicitado.** Rodar testes da API e build iOS no macOS. Confirmar que o novo IPA tem o identificador correto, não contém arquivos privados e corresponde ao commit escolhido. Gerar SHA-256 e conferir o arquivo após upload. Não substituir a release anterior por engano.

**Critério para dizer que funcionou:** o iPhone reproduz dois episódios distintos selecionados na interface, com áudio e vídeo, permite avançar e trocar de episódio e permanece no Tomato. O usuário já confirmou o primeiro episódio remoto no aparelho.
