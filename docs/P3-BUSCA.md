# P3 — pesquisa e gêneros

O seletor da aba Busca recebe seus valores de `meta.genres` de `/animes`, sem lista fixa ou classificação local. A solicitação é independente da busca: se não puder carregar os gêneros, mostra erro e permite tentar novamente, enquanto a pesquisa por texto continua disponível. Uma resposta sem lista ou com lista vazia é tratada como indisponível.

`FireSearchQuery` monta os parâmetros por `URLQueryItem`, incluindo simultaneamente `q`, `genre` e `page` quando aplicáveis. Mantém a exceção preexistente para TQQ. Pesquisa vazia usa `/animes` e busca textual usa `/animes/pesquisar`. Ao mudar texto ou gênero, uma nova identidade de resultados reinicia a paginação e cancela a tarefa anterior; uma checagem de cancelamento antes de aplicar resultados impede respostas antigas. Páginas são deduplicadas por ID, e falhas mantêm os resultados existentes e permitem repetir a página.

Testes `FireSearchQueryTests` verificam rotas, valores combinados, caracteres especiais e paginação. Verificação adicional precisa ocorrer no macOS e no iPhone: mudanças rápidas, falhas de rede, ausência de gêneros e paginação com filtro. A API não é versionada; respostas e classificação dos gêneros podem mudar. Este trabalho não altera a Home.

O código valida que a página devolvida corresponde à solicitada antes de adicionar itens; respostas de tentativa anterior são descartadas. `FireRequestURL` codifica sinal de mais literal para preservar pesquisas em servidores que interpretam a query como formulário. Os testes puros simulam os identificadores de requisição, página errada e retry, mas ainda não simulam transporte HTTP, integração SwiftUI ou cancelamento real de uma sessão de rede; esses casos não devem ser considerados validados até teste apropriado.
