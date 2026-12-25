# Checkpoint 001 — Fundação local
- A01: estrutura local criada, Git inicializado e documentos preservados.
- A02: Next.js/React/TypeScript, npm workspaces, lockfile e base de aplicação criados.
- A03: parcialmente iniciado: teste unitário de contrato/privacidade e workflow de checks local/pipeline; lint, testes completos e CI remoto ainda pendentes.
- Validação: 2 testes passaram, TypeScript sem erros e build Next.js concluído com rotas / e /api/health.
- Smoke HTTP: tentativa de iniciar em 127.0.0.1:3127 bloqueada por EPERM neste ambiente. A compilação foi verificada, mas renderização ao vivo e HTTP ainda precisam ser validados em ambiente com permissão de escuta.
- Dependências instaladas offline utilizando cache local copiado para área temporária. Não houve contratação ou download de serviços.
- npm workspaces provisório (pnpm ausente). Versões disponíveis no cache fixadas no lockfile; revisar atualizações e vulnerabilidades antes de qualquer deploy.
- Sem autenticação, RLS, banco, credenciais, integração, deploy ou dados reais ainda. Próxima fase: A04 threat model e A05 banco DEV.
