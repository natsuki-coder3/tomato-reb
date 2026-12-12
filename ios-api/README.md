# Cliente experimental de API

Pacote Swift independente da interface. Implementa caminhos observados no aplicativo Android; a autenticação e a maioria dos formatos completos de resposta não foram confirmados. A ponte nativa do Android usa sessão e restringe rotas autenticadas; cabeçalhos configuráveis não demonstram nem substituem compatibilidade com essa sessão. Não há credenciais nem URL de servidor incorporada no cliente. Retornos genéricos são representados por `JSONValue`; uma resposta vazia resulta em `.null`. Números são representados como `Double`, portanto inteiros muito grandes podem perder precisão.

Forneça uma URL e cabeçalhos autorizados, obtidos legitimamente, no momento de criar `TomatoAPI`. Não armazene senhas no código. A versão enviada no cabeçalho `x-app` é fornecida pelo chamador. A busca aceita valores JSON genéricos para campos cujo tipo ainda não foi verificado. Parâmetros de paginação e filtros também precisam de validação com respostas reais.

```swift
import TomatoAPI

let client = try TomatoAPI(baseURL: URL(string: "https://example.invalid")!)
let categories = try await client.categories()
let typedCategories = try await client.categoryList()
```

O endereço no exemplo é ilustrativo, não uma configuração funcional. Em 12/12/2026, uma consulta pública sem autenticação a `https://prod-api.tomatoanimes.com/v2/content/categories` retornou 12 categorias, cada uma com `name`, `cape` e `color`, além de um envelope com `status`, `message` e `categories`. `categoryList()` interpreta esse formato com `CategoriesResponse` e `TomatoCategory`; `imageURL` aceita somente URLs HTTPS válidas. O serviço pode mudar sem aviso. As demais rotas ainda precisam de validação.

Em uma máquina com Swift 5.9 ou posterior execute `swift test` nesta pasta. O pacote não constrói um IPA e não substitui autenticação, player ou interface.
