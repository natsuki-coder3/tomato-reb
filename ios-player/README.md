# Componente de reprodução para iOS

`TomatoVideoPlayer.swift` contém uma view SwiftUI isolada que recebe uma URL de mídia já autorizada. Ela usa `AVPlayer` e `VideoPlayer`, mostra carregamento e falhas e permite tentar novamente. O player é pausado ao sair da tela ou ao substituir a URL.

Exemplo de integração no alvo iOS:

```swift
TomatoVideoPlayer(url: mediaURL, title: "Episódio 1")
```

Use `autoplay: false` para deixar a reprodução sob controle do usuário. A view deve ser adicionada a um projeto com suporte a SwiftUI, AVKit e concorrência Swift; a integração proposta deve definir o iOS 15 ou superior.

O componente não busca episódios, não autentica requisições nem implementa seleção manual de qualidade, histórico, anúncios, Cast ou legendas externas. Aceita somente URLs que o AVPlayer consiga acessar diretamente e não configura cabeçalhos HTTP personalizados. Formato, codecs, permissões de rede, reprodução real e comportamento da interface dependem de teste com mídia autorizada em um iPhone.

Este arquivo foi preparado no Windows. Até o momento não foi compilado com Xcode nem testado em dispositivo iOS.
