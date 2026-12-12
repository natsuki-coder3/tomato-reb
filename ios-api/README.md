# Cliente experimental de API

Pacote Swift independente da interface. Implementa apenas os caminhos observados em `analysis/TELAS.md`; o endereço-base, autenticação e formatos completos de resposta não foram confirmados. A ponte nativa do Android usa sessão e restringe rotas autenticadas; cabeçalhos configuráveis não demonstram nem substituem compatibilidade com essa sessão. Não há credenciais nem URL de servidor no pacote. Retornos são representados por `JSONValue`; uma resposta vazia resulta em `.null`. Números são representados como `Double`, portanto inteiros muito grandes podem perder precisão.

Forneça uma URL e cabeçalhos autorizados, obtidos legitimamente, no momento de criar `TomatoAPI`. Não armazene senhas no código. A versão enviada no cabeçalho `x-app` é fornecida pelo chamador. A busca aceita valores JSON genéricos para campos cujo tipo ainda não foi verificado. Parâmetros de paginação e filtros também precisam de validação com respostas reais.

```swift
import TomatoAPI

let client = try TomatoAPI(baseURL: URL(string: "https://example.invalid")!)
let categories = try await client.categories()
let results = try await client.search(text: "anime", contentType: .string("anime"), page: 0)
```

O endereço e tipo no exemplo são ilustrativos, não uma configuração funcional. Em uma máquina com Swift 5.9 ou posterior execute `swift test` nesta pasta. O pacote não constrói um IPA e não substitui autenticação, player ou interface.
