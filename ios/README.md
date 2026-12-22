# Base iOS pessoal

Esta é uma base SwiftUI para iOS 16 ou posterior. A tela inicial solicita as categorias públicas do Tomato. Na aba Busca, digite o título de um anime e pressione **Buscar** para consultar o AniList e abrir os detalhes de um resultado. A busca mostra dados do catálogo. A disponibilidade de streaming, o feed do Tomato, o login e a integração do player em `../ios-player` ainda estão pendentes.

## Preparar e compilar no macOS remoto

O computador Windows pode editar estes arquivos, mas é necessário um ambiente macOS com Xcode e [XcodeGen](https://github.com/yonaskolb/XcodeGen) para compilar. Preserve as pastas irmãs `ios`, `ios-api` e `ios-player` no ambiente remoto, pois o projeto referencia as três. A compilação remota compartilha esses arquivos com o serviço escolhido.

No macOS, a partir desta pasta:

```sh
xcodegen generate --spec project.yml
xcodebuild -project TomatoPersonal.xcodeproj -scheme TomatoPersonal \
  -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

Para produzir um pacote **sem assinatura para dispositivo**, execute `sh build-unsigned.sh`. O resultado fica em `build/unsigned/TomatoPersonal-unsigned.ipa`. Ele não pode ser aberto no iPhone sem assinatura; a assinatura e a instalação com ferramenta compatível precisam ser validadas no aparelho. A compilação para simulador produz um binário diferente e não instala no iPhone.

O identificador `local.tomato.personal` é provisório e pode ser alterado conforme os requisitos do perfil de assinatura; não representa o identificador do aplicativo original. Não coloque credenciais, certificados ou senhas no repositório.

## Estado da validação

O projeto é gerado de `project.yml`; o arquivo `.xcodeproj` não está incluído. O GitHub Actions gerou o projeto e compilou a prévia sem assinatura em macOS; os testes do pacote API passaram. A interface e a instalação ainda não foram verificadas em um iPhone.

## GitHub Actions

O workflow `.github/workflows/ios-build.yml`, na raiz do projeto, pode ser iniciado manualmente na aba Actions do repositório. Ele executa os testes do pacote API, compila no macOS e guarda o IPA sem assinatura como artefato por sete dias. O `.gitignore` exclui os APKs, arquivos ZIP, ferramentas baixadas e análise local. Verifique o conteúdo antes de enviar qualquer arquivo para o GitHub.
