# Carteira comercial compartilhada — Núcleo Pro

Decisão: todo membro ativo da imobiliária pode consultar os imóveis atualmente publicados por ela, independentemente de equipe. A consulta não é uma concessão de permissão de gestão.

- Carteira geral (padrão): anúncios elegíveis para o portal da organização + fichas privadas que o membro já podia consultar.
- Minha equipe: recorte pelos responsáveis vinculados às equipes das quais o membro participa ou que gerencia. Sem equipe, o membro mantém acesso à carteira geral.
- Meus imóveis: cadastrados pelo próprio membro ou atribuídos a ele.
- Rascunhos, anúncios retirados e outros imóveis não elegíveis mantêm o acesso privado original.
- As fichas compartilhadas usam projeção explícita das características e condições públicas, código interno e responsável. Fotos passam pelo endpoint público sanitizado. Nunca retornam informações privadas do proprietário, endereço completo, documentação, negociação interna, histórico ou slots privados.
- As permissões existentes, RLS, aprovação e endpoints de escrita não são alterados. A equipe é um filtro visual, não uma nova concessão de acesso privado.
- Uma revogação de membro ou retirada de publicação invalida a consulta compartilhada na próxima requisição.
- Migração: 20261225001800_shared_commercial_portfolio.sql. Testes SQL: 18_shared_commercial_portfolio.sql.

## Continuidade de publicação (019)
A mudança no histórico de permissões (incluindo convite e aceite de corretor) não invalida uma publicação já autorizada. Pedidos pendentes de aprovação permanecem vinculados à versão das permissões. A publicação continua condicionada ao anúncio disponível, revisões atuais, credencial verificada, organização e solicitante ativos, ausência de bloqueio de moderação e estado ready. Alterações autorizadas de valor e conteúdo conservam a publicação, mas alterações de identidade/endereço não. A migração recupera vínculos públicos faltantes somente para publicações elegíveis, sem reativar solicitações explicitamente stale/rejected.
