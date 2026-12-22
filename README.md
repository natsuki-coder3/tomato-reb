<div align="center">

# 🍅 Tomato para iOS

### Um tomate tentando entrar no ecossistema da maçã. 🍎

**Android → investigação → iPhone** ✨

![Status: em desenvolvimento](https://img.shields.io/badge/status-em%20desenvolvimento-ff6347?style=for-the-badge)
![Plataforma: iOS](https://img.shields.io/badge/plataforma-iOS-333333?style=for-the-badge&logo=apple)
![Uso: pessoal](https://img.shields.io/badge/uso-pessoal-f2a900?style=for-the-badge)

[🍅 Baixar a prévia](https://github.com/natsuki-coder3/tomato-reb/releases/tag/v0.2.0-preview) · [🔧 Compilações](https://github.com/natsuki-coder3/tomato-reb/actions) · [📖 Sobre o projeto iOS](ios/README.md)

</div>

---

## 🌱 O que está crescendo aqui?

Uma tentativa de levar o Tomato para iOS a partir do aplicativo Android, **sem acesso ao código-fonte original**. O projeto é experimental e independente dos criadores originais.

O que temos por enquanto é uma **base inicial** em SwiftUI. A tela inicial mostra categorias do Tomato, e a aba Busca consulta o catálogo do AniList. O feed do Tomato, o login e a reprodução no player ainda não estão conectados.

## 🧺 O que já tem na cesta

- Busca por título no AniList, com capas, sinopses e detalhes dos animes.
- Cliente HTTP do Tomato para as categorias públicas e para caminhos observados no Android que ainda precisam de validação.
- Um componente inicial de vídeo que recebe uma URL já autorizada, ainda sem integração com o aplicativo.
- Compilação no GitHub Actions, para trabalhar no Windows sem precisar de um Mac próprio.

## 📲 Quer testar a prévia?

1. Abra a [release de prévia](https://github.com/natsuki-coder3/tomato-reb/releases/tag/v0.2.0-preview) e baixe `TomatoPersonal-unsigned.ipa` em **Assets**.
2. Use a **AltStore Classic** para assinar e instalar o arquivo no iPhone.
3. Explore a estrutura inicial sabendo que as funções do aplicativo ainda estão em construção.

A instalação da prévia pela AltStore ainda não foi confirmada.

## 🪴 Próximos cuidados

- [ ] Entender a sessão e a autenticação usadas pelo aplicativo Android.
- [ ] Conectar as telas aos dados disponíveis e autorizados.
- [ ] Adaptar e testar a reprodução, as legendas e o histórico.
- [ ] Testar a compilação e a instalação em um iPhone real.

## 🛠️ Para mexer no projeto

| Pasta | O que contém |
| --- | --- |
| [`ios/`](ios/) | Base do aplicativo SwiftUI e instruções de compilação |
| [`ios-api/`](ios-api/) | Cliente inicial para os caminhos de API identificados |
| [`ios-player/`](ios-player/) | Componente inicial de reprodução de vídeo |

O workflow em `.github/workflows/ios-build.yml` é iniciado manualmente e produz um IPA **sem assinatura**. As instruções estão em [`ios/README.md`](ios/README.md).

---

<div align="center">

Feito de curiosidade, café e um tomate com grandes sonhos. 🍅💭

</div>
