# Threat model 001 — fundação de identidade
Estado: inicial, revisão contínua. Ativos: sessões, vínculos, dados privados de organizações, credenciais profissionais e logs. Fronteiras: navegador não confiável; sessão verificada e contexto servidor; Postgres/RLS; workers futuros; serviços externos.
- Identidade forjada / troca de ID de organização: sessão verificada, vínculo atualizado no banco, escopo derivado e políticas RLS.
- Elevação de papel: nenhum grant direto de escrita de memberships; bootstrap aceita somente usuário autenticado; delegação granular futura deve validar teto.
- Revogação: checar vínculo ativo e estado organizacional em cada operação sensível, não confiar apenas em claims antigos.
- Funções privilegiadas: search_path fixo, FKs, grants explícitos, parâmetros tipados e funções narrowly scoped; revisar owner e exposição antes de produção.
- Vazamento em cache/log: dados privados não entram em cache compartilhado e segredos não são registrados.
- Abuso de bootstrap: rate limit, verificação e regras de onboarding pendentes antes da exposição pública; cria apenas organização pending.
- Testes de isolamento em Postgres com duas empresas e agente; testes TypeScript não substituem RLS. Teste Docker utiliza ambiente descartável com shim e não valida login real.
- Autenticação dinâmica, MFA, papéis personalizados, aprovações, permissões de publicação, auditoria completa, monitoramento e incidentes continuam itens do backlog, não promessas implantadas.
