<div align="center">

# 🍅 Tomato para iOS

### Um tomate tentando entrar no ecossistema da maçã. 🍎

**Android → investigação → iPhone** ✨

![Status: em desenvolvimento](https://img.shields.io/badge/status-em%20desenvolvimento-ff6347?style=for-the-badge)
![Plataforma: iOS](https://img.shields.io/badge/plataforma-iOS-333333?style=for-the-badge&logo=apple)
![Uso: pessoal](https://img.shields.io/badge/uso-pessoal-f2a900?style=for-the-badge)

[🍅 Baixar o Tomato 1.0.0](https://github.com/natsuki-coder3/tomato-reb/releases/tag/v1.0.0) · [🔧 Compilações](https://github.com/natsuki-coder3/tomato-reb/actions) · [📖 Sobre o projeto iOS](ios/README.md)

</div>

---

## 🌱 O que está crescendo aqui?

Uma tentativa de levar o Tomato para iOS a partir do aplicativo Android, **sem acesso ao código-fonte original**. O projeto é experimental e independente dos criadores originais.

O aplicativo em SwiftUI oferece o catálogo AnimeFire com busca, temporadas, episódios e reprodução no iPhone.

## 🧺 O que já tem na cesta

- Catálogo AnimeFire com busca, escolha de temporada, episódio e faixa de áudio.
- Favoritos salvos no aparelho e ajustes para abertura do player em tela cheia.
- Busca de metadados AniList e categorias na tela inicial.
- Compilação no GitHub Actions, para trabalhar no Windows sem precisar de um Mac próprio.

## 📲 Instalação

1. Abra a [release 1.0.0](https://github.com/natsuki-coder3/tomato-reb/releases/tag/v1.0.0) e baixe `Tomato-Principal-unsigned.ipa` em **Assets**.
2. Use a **AltStore Classic** para assinar e instalar o arquivo no iPhone.
3. Abra o catálogo e escolha um episódio.

O IPA requer assinatura para instalação. O player não força a orientação horizontal.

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
