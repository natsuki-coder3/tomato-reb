# Base iOS pessoal

Esta é uma base SwiftUI para iOS 16 ou posterior com abas de início, busca e favoritos. O projeto inclui o código inicial do cliente HTTP em `../ios-api` e do player em `../ios-player`, mas as telas ainda não estão conectadas a eles. Não contém catálogo nem login funcional e não é uma versão funcional do aplicativo original.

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

O projeto é gerado de `project.yml`; o arquivo `.xcodeproj` não está incluído. Esta base foi criada em Windows sem acesso a Xcode, por isso a geração, compilação, interface e instalação ainda não foram verificadas em macOS ou iPhone.

## GitHub Actions

O workflow `.github/workflows/ios-build.yml`, na raiz do projeto, pode ser iniciado manualmente na aba Actions de um repositório privado. Ele executa os testes do pacote API, compila no macOS e guarda o IPA sem assinatura como artefato por sete dias. A configuração ainda não foi executada; erros de compilação ou de testes podem exigir correções. O `.gitignore` exclui os APKs, arquivos ZIP, ferramentas baixadas e análise local. Verifique o conteúdo antes de enviar qualquer arquivo para o GitHub.
