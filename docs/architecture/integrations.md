# Hub de integrações (fundação)

A aba Integrações é visível ao diretor e aos administradores individualmente autorizados pelo diretor. A autorização é revalidada em cada RPC, com RLS nas tabelas privadas. Mudança de função ou suspensão revoga a delegação. Não há credenciais de portais armazenadas ou endpoints externos ativos nesta entrega: cada adaptador deverá ser homologado com contrato, API/feed autorizado, credenciais seguras, worker e monitoramento próprios.

## Contratos e seleção por imóvel

Cada organização registra separadamente o portal e as modalidades contratadas. Normal, Destaque e Super destaque são categorias internas; a interface utiliza rótulos padronizados pelo Núcleo, e a imobiliária informa somente os limites de acordo com o contrato. Os rótulos oficiais e modalidades adicionais de cada portal serão administrados pelo Núcleo Control durante a homologação, sem edição manual pelas imobiliárias. Destaques só aparecem quando existe capacidade informada, e só podem ser escolhidos por gestor de integrações ou profissional autorizado explicitamente. As escolhas são planos locais, não transmissões ou consumos reais. A checagem e reserva da capacidade são serializadas por organização; não se aplica um limite arbitrário ao estoque. Contratos não podem reduzir capacidade abaixo dos planos salvos. Quando o imóvel deixa de estar disponível, as reservas locais são liberadas; ao reativar, o profissional poderá selecionar os canais novamente. Sem capacidade normal informada, o Núcleo não impõe limite local; a homologação futura validará a disponibilidade real e eventuais contratos compartilhados entre portais.

A ficha de imóvel permite selecionar canal e modalidade no bloco de publicação e salvar o planejamento. Para publicar no Núcleo e salvar as escolhas ao mesmo tempo, uma RPC faz ambas as operações em uma transação, preservando as permissões, verificação e aprovação interna existentes. Se publicar falhar, as escolhas não são alteradas. Nenhum canal externo recebe conteúdo ou cobrança nesta fase.

## Migração CSV

O primeiro adaptador recebe CSV UTF-8 (separado por vírgula ou ponto e vírgula, com aspas, textos multilinha e nomes de colunas conhecidos). O modelo tem campos de ficha, código externo, propósito e preço. A prévia grava um lote isolado e classifica cada linha; a confirmação importa somente as linhas prontas como rascunhos, por meio das mesmas RPCs de cadastro e intake. A chave organização + origem normalizada + referência externa + finalidade impede a duplicação por reimportação. Imóveis preexistentes são preservados: nada é sobrescrito ou apagado; duplicados ficam identificados. A confirmação é idempotente. Falhas de dados são registradas por linha; erro de autorização aborta a transação.

Lotes de até 1.000 registros e 5 MB são limites de transporte/processamento, não limites de carteira. Dados de fotos, URLs remotas, proprietários e colunas fora do modelo não são importados; nenhum recurso remoto é baixado. XML e XLSX nativo exigem adaptadores validados, e o Excel pode exportar CSV UTF-8 nesse intervalo. Antes de importar carteiras reais: homologar mapeamento, migração de mídias, identificação e reconciliação de imóveis já existentes, capacidade de grandes lotes, política de retenção/purga de prévias e logs, e testes de desempenho.

## Endereços e testes internos

O detalhamento de cada portal exibe os endereços de teste, disponíveis mesmo antes do registro de contrato. As rotas `/api/integracoes/teste/:org/:provider/:kind` exigem sessão confirmada e a mesma autorização de gestão do hub em cada chamada. Não são endpoints públicos para os fornecedores. Não usam segredo em URL e não são cacheáveis.

- `xml` (GET): amostra estrutural estática, com dados fictícios, VRSync (ZAP, Viva Real e OLX) e Chaves na Mão. Não é um feed completo nem exporta dados reais. Imovelweb permanece pendente de especificação.
- `leads` (POST): verifica uma resposta interna com evento sintético de formato Núcleo, sem criação de lead ou persistência de dados.
- `relatorio` (POST, Grupo OLX): mesmo teste interno, para relatório. POST exige mesma origem, JSON limitado e evento sintético exato.

Referências técnicas: https://developers.grupozap.com/ e https://chavesnamao.github.io/xml-documentation/. A produção terá rotas próprias, autenticação acordada com cada portal, mapeamento completo, quotas e modalidades específicas (inclusive contratos compartilhados), seleção de anúncios ativos/autorizados, mídia pública segura, sincronização e retirada, recepção idempotente de leads e processamento de relatórios. Não reutilizar a rota interna como webhook externo.
