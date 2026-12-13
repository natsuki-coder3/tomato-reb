# Componente de reprodução para iOS

`TomatoVideoPlayer.swift` contém uma view SwiftUI isolada que recebe uma URL de mídia já autorizada. Ela usa `AVPlayer` e `VideoPlayer`, mostra carregamento e falhas e permite tentar novamente. O player é pausado ao sair da tela ou ao substituir a URL.

Exemplo de integração no alvo iOS:

```swift
TomatoVideoPlayer(url: mediaURL, title: "Episódio 1")
```

Use `autoplay: false` para deixar a reprodução sob controle do usuário. A view deve ser adicionada a um projeto com suporte a SwiftUI, AVKit e concorrência Swift; a integração proposta deve definir o iOS 15 ou superior.

O componente não busca episódios, não autentica requisições nem implementa seleção manual de qualidade, histórico, anúncios, Cast ou legendas externas. Aceita somente URLs que o AVPlayer consiga acessar diretamente e não configura cabeçalhos HTTP personalizados. Formato, codecs, permissões de rede, reprodução real e comportamento da interface dependem de teste com mídia autorizada em um iPhone.

Para testar o player dentro do Tomato, adicione `--test-player` aos argumentos de execução do esquema Debug no Xcode e rode o app. Use **Abrir vídeo dos Arquivos** para escolher um vídeo local, ou **Testar stream da Apple** para carregar o HLS [Bip Bop](https://developer.apple.com/streaming/examples/). Os dois caminhos usam o `TomatoVideoPlayer`. Use os controles nativos para verificar vídeo, áudio, pausa e avanço. A compilação e a reprodução no iOS ainda precisam ser verificadas.

Para testar por instalação no iPhone, selecione `player_test` ao executar **Build iOS (unsigned)** no GitHub Actions ou rode `sh ios/build-unsigned.sh --player-test` no macOS. O `TomatoPlayerTest-unsigned.ipa` requer assinatura, tem um identificador próprio e abre direto na tela de teste. Coloque o MP4 em Arquivos no iPhone antes de escolher o vídeo no app.
