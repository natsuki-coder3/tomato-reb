# Base iOS pessoal

Aplicativo SwiftUI para iOS 16 ou posterior com catálogo AnimeFire, busca, favoritos locais e ajustes. A tela inicial solicita categorias usando o cliente em `../ios-api`, e o catálogo usa o player em `../ios-player` para reproduzir episódios.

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

O projeto é gerado de `project.yml`; o arquivo `.xcodeproj` não está incluído. O GitHub Actions compilou a versão principal sem assinatura em macOS e executou os testes do pacote API. A reprodução no catálogo de teste foi confirmada no iPhone. As novas telas de favoritos e ajustes ainda precisam ser verificadas no aparelho.

## GitHub Actions

O workflow `.github/workflows/ios-build.yml`, na raiz do projeto, pode ser iniciado manualmente na aba Actions do repositório. Ele executa os testes do pacote API, compila no macOS e guarda o IPA sem assinatura como artefato por sete dias. O `.gitignore` exclui os APKs, arquivos ZIP, ferramentas baixadas e análise local. Verifique o conteúdo antes de enviar qualquer arquivo para o GitHub.
