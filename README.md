# Núcleo
Fundação local v0.1.0. Plataforma imobiliária independente, em desenvolvimento. Não é um produto público funcional.

## Executar
Requisitos: Node 24 e npm 11. Na raiz do projeto:

```sh
npm ci
npm run dev
```

Acesso: http://localhost:3000. Diagnóstico público mínimo: /api/health.

```sh
npm run test
npm run typecheck
npm run build
```

## Organização
- apps/web: aplicação Next.js, atualmente uma fundação local;
- apps/worker, packages, services, supabase, infra: reservas arquiteturais, ainda sem implementação;
- docs/product e docs/architecture: requisitos e decisões aprovadas;
- tests: testes iniciais de fundação.

Não há integração com fornecedores, banco real, dados de clientes, hospedagem ou assinatura contratada. Não registre segredos no repositório. A área pública inicial foi marcada como noindex; isso não é controle de acesso. Não publique esta fundação.

Gerenciador de pacotes: npm workspaces adotado provisoriamente porque pnpm não está instalado no ambiente. Qualquer alteração deverá ser registrada e manter lockfile reproduzível.

### Testes de banco (descartável)
Com Docker Desktop em execução, na raiz:

```sh
npm run db:test
```

O comando pode baixar a imagem PostgreSQL 16 caso não exista localmente. Cria uma instância temporária sem portas expostas nem dados reais e remove seu projeto exclusivo ao final. Usa um shim **somente para testes** de auth.uid() e roles; isso valida RLS PostgreSQL, não autenticação Supabase real. A migração oficial está em supabase/migrations. Não aplique o shim em projetos Supabase. Integração Auth real, implantação/segredos e políticas granulares ainda pendentes.

### Autenticação local (Supabase)
Use o CLI fixado no projeto, com Docker Desktop ativo. A configuração local mantém o schema privado;
apenas RPCs explicitamente autorizadas criam/consultam o perfil próprio. O perfil profissional começa pendente.
Após inicializar o Supabase, use `npx supabase migration up` para aplicar migrações pendentes e
`npm run auth:configure` para gravar somente a URL e chave publicável em apps/web/.env.local (ignorado pelo Git).
Reinicie o servidor Next.js, abra http://localhost:3000/cadastro e confirme o e-mail pelo Mailpit local
(http://127.0.0.1:54324), no mesmo navegador. Use dados fictícios. Não copie chaves secretas.
Autenticação por e-mail/senha é real; e-mail é capturado localmente e não enviado à internet.
Validação CRECI, recuperação de senha, MFA, proteção antiabuso e produção ainda pendentes.
