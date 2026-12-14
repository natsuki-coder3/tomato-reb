# Plano técnico — recursos offline

Este documento é um plano para uma etapa futura. Ele não ativa cache, sincronização entre aparelhos ou download de episódios. As decisões de capacidade e prazo abaixo são propostas ajustáveis, sujeitas a medições no iPhone 11 e à confirmação dos contratos da fonte de dados.

## Situação e limites

O app usa iOS 16 ou posterior. A API de catálogo é acessada por rede; as imagens usam `AsyncImage`; favoritos e histórico usam dados locais em `UserDefaults`. Esses dados não garantem que um episódio esteja disponível sem rede. O player obtém URLs de reprodução da API e elas podem expirar; não tratar uma URL salva como download nem exibir um botão offline para mídia não armazenada e autorizada.

Não há, neste plano, dependências novas, alterações do serviço ou promessa de sincronização em nuvem. O funcionamento offline de um item deve ser descrito pelo que está realmente disponível: metadados, imagem ou vídeo autorizado.

## Metadados

- Criar uma camada de repositório para catálogo, detalhes e episódios, separada das telas, somente quando o recurso for implementado. Ela deve manter identidade estável da origem e registrar versão do formato, instante da última atualização e dados validados.
- Usar o cache HTTP de `URLSession` quando as respostas permitirem, respeitando `Cache-Control`, `ETag` e `Last-Modified`. Para dados que precisem sobreviver à expiração HTTP, considerar armazenamento local versionado, limitado e descartável. Não supor que todas as respostas da API autorizam cache persistente: confirmar cabeçalhos e condições de uso.
- Se uma revalidação retornar HTTP 304 e a cópia local correspondente estiver ausente ou corrompida, repetir uma vez a consulta sem validadores; um 304 sozinho não fornece corpo utilizável. Limitar a repetição e mostrar falha se o servidor continuar sem enviar dados.
- Com rede, exibir dados locais identificados como desatualizados e atualizar em segundo plano quando apropriado. Sem rede, mostrar os últimos dados válidos e sua idade; caso não haja cópia, apresentar estado vazio e opção de tentar novamente. Falhas ou respostas incompletas não devem sobrescrever um registro válido.
- Definir prazos por tipo de dado após observação da origem: detalhes mudam em ritmo diferente de disponibilidade de episódios. Testar expiração, erros HTTP, dados antigos, mudanças de esquema, dados corrompidos e ausência de espaço. Não armazenar credenciais, URLs temporárias de streams nem parâmetros de sessão em cache de metadados.

## Imagens e armazenamento

- Avaliar `URLCache` e uma camada de imagens em disco apenas se medições demonstrarem que o cache padrão é insuficiente. Usar `Library/Caches`, permitir que o iOS remova o conteúdo e reconstruir imagens sob demanda. Não colocar conteúdo descartável no backup do iCloud.
- Limitar espaço em disco e memória, reduzir imagens ao tamanho de exibição e eliminar itens menos recentes quando o limite for atingido. Como ponto de partida para experimento, comparar limites de 100 MB em disco e 20 MB em memória; não são compromissos de produto. Medir rolagem e picos de memória no iPhone 11.
- Conferir dimensões, tipo e tamanho de imagens antes de decodificar e usar downsampling adequado; rejeitar arquivos com dimensões ou alocação estimada acima dos limites definidos, mesmo quando o arquivo compactado for pequeno.
- Em Ajustes, oferecer tamanho ocupado e ações separadas para limpar imagens e metadados descartáveis. Não apagar automaticamente favoritos, histórico ou downloads autorizados ao limpar cache. Tratar disco cheio, interrupção de escrita e remoção de cache pelo sistema.
- Coordenar cota e escritas concorrentes em um único responsável. Escrever em arquivo temporário na mesma área, confirmar tamanho e validação e substituir atomicamente; limpar parciais após falha ou encerramento. Uma geração de cache incrementada ao limpar impede que respostas ou escritas iniciadas antes da limpeza recriem entradas antigas.

## Histórico e favoritos locais

- Usar uma única fonte de verdade local para histórico e progresso, compartilhada pela Home e pela aba Assistindo. Preservar registros existentes e migrá-los com versão e teste de ida e volta, sem perda silenciosa. Guardar identificador da série e episódio, posição e duração quando conhecidas, e data de atualização; evitar URLs de mídia e segredos.
- Salvar progresso periodicamente durante a reprodução e em eventos de pausa, troca de episódio e saída, com escritas limitadas; ignorar tempos inválidos e não substituir progresso válido por zero devido a carregamento ou falha. Tratar avanço automático, reinício intencional, fim do episódio, exclusão e falha de gravação.
- Após remover um item, invalidar tarefas de progresso da sessão anterior por identificador de sessão ou geração, inclusive callbacks já em voo; somente uma nova ação explícita de reprodução pode recriar o registro.
- Favoritos devem continuar legíveis e removíveis sem rede, com os metadados de apresentação locais disponíveis. Se um título não tiver cópia local, exibir informação incompleta de maneira explícita. Não presumir que o conteúdo está reproduzível.
- Usar proteção de dados adequada à sensibilidade dos hábitos de visualização, política explícita de backup e ações para apagar histórico e favoritos. `UserDefaults` não deve ser tratado como armazenamento criptografado; credenciais futuras, se necessárias, pertencem ao Keychain.

## Retorno da conexão e conflitos

- Ao recuperar a conexão, revalidar dados expirados sob demanda com limite de concorrência, cancelamento e backoff; evitar refazer o catálogo inteiro, consumir rede celular sem necessidade ou iniciar múltiplas atualizações simultâneas. O app deve continuar utilizável enquanto atualiza.
- Histórico e favoritos atuais são locais. Não prometer sincronização entre aparelhos sem serviço autenticado, autorização e um contrato específico. Se um serviço de sincronização for criado, planejar fila persistente de alterações, IDs e versões, operações idempotentes, exclusões com tombstones e tratamento de conflitos. Não usar apenas horário do aparelho como regra de resolução: relógios podem divergir.
- Testar queda durante envio, respostas duplicadas ou fora de ordem, exclusão concorrente, duas sessões e armazenamento cheio. Informar ao usuário quando uma alteração estiver pendente ou houver conflito que não possa ser resolvido com segurança.

## Downloads futuros de conteúdo autorizado

- Antes de oferecer download, confirmar permissão explícita do titular e do provedor para cada conteúdo, formato e período. Avaliar expiração, remoção de autorização, limites por aparelho e eventuais licenças DRM; não usar URLs temporárias de streaming como autorização para baixar.
- Se a fonte permitir HLS offline, avaliar as APIs nativas apropriadas, incluindo `AVAssetDownloadURLSession` e, quando aplicável, gerenciamento de licenças persistentes suportadas. Para arquivos autorizados, avaliar `URLSession` em segundo plano. A decisão depende do formato e do contrato do provedor.
- Planejar fila, retomada segura, espaço livre, escolha de rede, exclusão, expiração, recuperação após encerramento e indicação clara do que está realmente disponível offline. Proteger arquivos e licenças conforme os requisitos do provedor e evitar incluí-los em backup sem necessidade.
- Testar apenas com mídia de teste própria ou explicitamente autorizada; verificar reprodução sem rede, licença expirada, espaço insuficiente, download interrompido e revogação. Nenhuma dessas capacidades está implementada agora.

## Sequência proposta e validação

1. Medir cache HTTP e memória existentes; documentar contratos de cache e privacidade.
2. Definir modelo versionado e migração dos dados locais, com testes de persistência e corrupção.
3. Adicionar cache limitado de metadados e imagens com estados explícitos de atualização e limpeza.
4. Testar reconexão e, somente se houver serviço apropriado, projetar sincronização autenticada.
5. Avaliar downloads apenas após obter fonte e licença compatíveis.

Testes automatizados devem cobrir políticas, migrações, expiração, limites, concorrência e falhas de disco/rede, incluindo 304 sem cópia, limpeza durante resposta em voo, duas escritas concorrendo pela última quota, interrupção de escrita e remoção seguida de callback atrasado. Simulador ajuda a verificar interface e estados, mas não substitui medições em iPhone 11 físico, incluindo consumo de memória, rede celular, encerramento do app e armazenamento sob pressão. Registrar quais testes foram efetivamente executados.
