# P1 — Início

A aba Início abre `FireHome`, sem componente de busca. Busca textual e filtros continuam na aba Busca; o catálogo completo permanece acessível pela Home, sem duplicar o campo de pesquisa.

As seções de lançamentos recentes, populares e novidades são obtidas de `/home`, usando respectivamente as chaves `new-episodes`, `most-liked` e `new-animes`. Um lançamento é um episódio, não um anime: ao tocá-lo, a tela resolve `/episode/{id}` para obter o anime e as faixas, busca a série e abre o episódio anunciado se o ID constar da lista. Se a série não incluir esse episódio, informa o problema e oferece acesso à série. Os demais cards abrem o anime diretamente. O app não pré-carrega streams nem modifica suas URLs. A Home usa rolagens horizontais com carregamento lazy e capas reduzidas quando disponíveis.

A decodificação isola individualmente itens ou seções malformados, mantém os dados válidos e exibe aviso e nova tentativa, inclusive se todos os itens forem inválidos; seção realmente vazia não aparece. Identificadores vazios, com espaços ou barras não são exibidos como links. Falha ao obter a resposta inteira exibe erro e nova tentativa. A resposta do catálogo não é inventada ou substituída por dados de teste em execução. `FireHomeModelTests` cobre formas reais reduzidas, valores nulos, estados vazios e isolamento de itens malformados.

Histórico e progresso não são implementados nesta tarefa: a Home está isolada e pode receber a seção de histórico na integração P2. A API externa pode mudar; é preciso testar erros parciais, navegação de episódios e comportamento com rede indisponível no iPhone. Os testes Swift e o build requerem o runner macOS.
