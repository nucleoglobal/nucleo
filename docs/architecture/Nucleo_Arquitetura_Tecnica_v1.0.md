# NÚCLEO — Arquitetura técnica
**Versão:** 1.0 | **Data:** 25/12/2026 | **Estado:** especificação para revisão, antes da implementação  
**Documento de origem:** Núcleo — Documento Mestre v1.5 (requisitos e decisões aprovadas).

## 1. Decisão arquitetural e objetivos

Adotar monólito modular em TypeScript para o núcleo comercial, com fronteiras explícitas e serviços especializados assíncronos quando necessários. Priorizar isolamento multi-tenant, rastreabilidade, previsibilidade de custos, manutenção e evolução incremental. Não criar microserviços distribuídos prematuramente. Vercel, Supabase e armazenamento de objetos serão serviços gerenciados separados. Esta especificação propõe implementações concretas; não constitui ambiente configurado nem garantia de capacidade.

Premissas: lançamento regional de venda e locação; piloto com meta ilustrativa de 10 imobiliárias/1.000 anúncios e 50 corretores; crescimento por demanda observada. Capacidade alvo inicial de validação: 10.000 anúncios ativos e pesquisas geográficas; teste de carga posterior com 100.000 anúncios sintéticos. Medir antes de aumentar limites.

## 2. Componentes e responsabilidades

| Componente | Responsabilidade | Proposta |
|---|---|---|
| Interface pública | Busca, detalhes, comparação, perfis, reputação, SEO | Next.js App Router/React/TypeScript |
| Interface profissional | Carteiras, leads, IA, benefícios, equipe | Next.js, módulos autenticados |
| Administração interna | Ocorrências, moderação, auditoria, suporte | Next.js, área e papel isolados |
| Aplicação/API | Regras de negócio, contratos, autenticação e autorização | TypeScript; APIs REST versionadas para integrações |
| Dados | Fontes de verdade transacionais e geográficas | PostgreSQL/Supabase e PostGIS |
| Autenticação | Sessão, recuperação, MFA para privilégios elevados | Supabase Auth |
| Mídia pública | Distribuição de imagens validadas | R2, domínio/CDN de mídia |
| Arquivos privados | Evidências, documentos autorizados, cópias de segurança | S3 com acesso privado e IAM restrito |
| Jobs | XML, deduplicação, otimização, notificações | Supabase Queues/pgmq durável, workers privados |
| Workers | Execuções assíncronas e processamento em lotes | Contêiner gerenciado, proposta inicial AWS ECS/Fargate; validar região, custo e dimensionamento antes de contratar |
| Avaliação | Cálculos estatísticos e comparáveis | Python, módulo worker/serviço privado sob demanda |
| IA | Adaptadores, ferramentas autorizadas, quotas | Interface independente de fornecedor; OpenAI inicialmente |
| Observabilidade | Erros, logs, métricas, rastros e alertas | OpenTelemetry + serviço gerenciado a selecionar |

Workers não devem depender de uma requisição web permanecer aberta. As funções web possuem limites de duração; importações grandes precisam de fila e workers [1,2]. Seleção final de provider de workers e observabilidade será uma decisão de implementação validada em staging.

## 3. Repositório proposto

Monorepo privado GitHub, uma única fonte de verdade. pnpm workspace (TypeScript) e ambiente Python separado com dependências fixadas.

    nucleo/
      apps/
        web/                 # Portal público, Pro e Admin com boundaries por rota
        worker/              # Consumidores Node/TypeScript
      services/
        valuation/           # Avaliação Python, privado
      packages/
        domain/              # Entidades, invariantes e regras
        application/         # Casos de uso, autorização, interfaces de serviço
        database/            # Repositórios, tipos e acesso permitido
        contracts/           # Schemas de entrada/saída e contratos de API
        ai/                  # Adaptadores, tools, políticas e medição
        ui/                  # Design system, acessibilidade, temas
        config/              # Configuração tipada, sem segredos
      supabase/
        migrations/
        tests/
        seed.sql             # Dados exclusivamente sintéticos
      tests/
        integration/
        e2e/
        security/
        load/
      docs/
        architecture/
        adr/
        runbooks/
      infra/
      .github/workflows/

Separar domínio/aplicação/infraestrutura; módulos não escrevem diretamente nas tabelas de outros domínios por conveniência. Evitar abstrações sem necessidade. ADRs (registros de decisões arquiteturais) para justificar mudanças; contratos revisados quando quebram compatibilidade.

## 4. Topologia e fronteiras de segurança

- Acesso público: navegador -> CDN/WAF -> web -> casos de uso -> consulta pública de imóveis/anúncios aprovados para exposição. Projeção pública explicitamente permitida, sem endereço privado, documentos ou contatos pessoais não autorizados.
- Profissional: navegador -> autenticação -> servidor -> membership ativa verificada -> aplicação -> PostgreSQL com RLS e privilégios mínimos. Não confiar no ID da organização recebido do cliente ou em esconder botões na UI.
- Admin: área lógica separada com MFA e RBAC específico. Ações sensíveis auditadas, elevação de privilégio controlada. Suporte não recebe acesso universal por padrão.
- Workers: rede e identidade de serviço restritas; validar escopo da tarefa, organização e entidade. Nenhum endpoint público de execução arbitrária.
- Imagens: URL assinada curta criada após autenticação e autorização de upload -> objeto privado temporário -> verificação -> geração de derivados -> publicação. URLs assinadas são credenciais temporárias [3].
- IA: nunca recebe chaves do banco, serviço admin ou documentos indiscriminadamente. Ferramentas específicas validam autorização, entrada e resultado; dados recuperados são tratados como conteúdo não confiável.

RLS não substitui controles de backend. Definir grants, schema de exposição, políticas por operação e testes de isolamento; papéis privilegiados que contornam RLS permanecem exclusivamente no servidor e são usados de forma excepcional [4]. Verificar views, funções com privilégios elevados, caches, relatórios, exportações e buscas semânticas.

## 5. Contratos e domínios

Domínios: identity, organizations, verification, properties, listings, media, search, leads, reputation, valuation, benefits, billing, referrals, integrations, admin, notifications, audit. Imóvel físico e anúncio/oferta são entidades distintas; oferta pertence à organização, imóvel pode agrupar ofertas legítimas.

Contratos de entrada e saída com schemas tipados, validação no servidor, erros estáveis, request ID e paginação por cursor para listas grandes. Dados monetários em unidades inteiras de moeda (centavos) e moeda explícita; datas UTC e exibição local; IDs opacos; GeoJSON/coordenadas e SRID consistente para geografia. Evitar floats para valores contratuais.

Exemplos de contratos a especificar:
- GET /api/v1/search: filtros, cursor, área geográfica, intenção; saída pública minimizada.
- GET /api/v1/properties/:id: imóvel e ofertas públicas.
- POST /api/v1/listings: criação idempotente, organização derivada da autorização.
- POST /api/v1/imports: inicia importação; retorno 202 e ID; status consultável.
- POST /api/v1/media/uploads: token curto para objeto específico; confirmação e validação posterior.
- POST /api/v1/leads: consentimento/contato, destino autorizado, deduplicação.
- POST /api/v1/reviews: interação comprovada, identidade e regras de elegibilidade.
- POST /api/v1/valuations: reserva de créditos, tarefa assíncrona, estimativa e metodologia.
- POST /api/v1/ai/search: intenção estruturada, validação determinística, busca e explicação.

Não expor endpoints administrativos por simplicidade. Webhooks: autenticar assinatura, validar payload, controlar replay e idempotência, limitar tamanho e registrar resultado. Contratos finais detalhados em OpenAPI antes de integrações externas.

## 6. Fluxos críticos

### 6.1 Publicação
Organização habilitada -> oferta validada -> tarefa de identificação -> agrupamento de alta confiança ou imóvel novo -> publicação -> ocorrências comuns revisáveis pós-publicação. Risco crítico fundamentado: contenção/revisão. Estado de oferta e imóvel canônico independentes; preservar autoria, regras de exibição e histórico de agrupamento. Desfazer associação incorreta.

### 6.2 Importação
Receber arquivo/XML autorizado -> validar tamanho, formato, origem e proteção contra XXE/SSRF -> criar importação, fingerprint e jobs -> upsert idempotente por origem+ID externo+organização -> processar mídia em lotes -> validar/agrupamento -> publicar elegíveis -> relatório de falhas. Retries limitados com backoff/jitter, fila de erros, métricas e reprocessamento seguro. Uma tarefa pode repetir execução: efeitos de negócio devem ser idempotentes apesar das garantias da fila. Não excluir estoque em massa por feed temporariamente incompleto; aplicar política explícita de sincronização e revisão.

### 6.3 Busca
Texto ou áudio autorizado -> transcrição quando aplicável -> intenção tipada (requisitos/preferências) -> consulta geográfica e filtros determinísticos -> ranking fundamentado -> explicações dos resultados. Busca tradicional permanece disponível quando IA falha. Não inventar correspondência/atributos. Busca pública não consulta clientes privados.

### 6.4 Créditos e indicação
Ledger imutável de movimentos, reserva transacional antes de processar operações pagas/em créditos, confirmação ou estorno em erro conforme política. Idempotência e reconciliador; limites por organização e usuário. Recompensa por indicação somente após validação do indicado e ativação real, com controles contra duplicação, autorreferência e abuso. Quantidades e política comercial são hipóteses a validar.

## 7. Dados e desempenho

PostgreSQL como fonte transacional única. Índices compostos por organização, status e datas para operações privadas; índices geográficos GiST/PostGIS; busca textual e vetorial apenas conforme necessidade e qualidade testadas; publicação por projeção explícita. Cache de conteúdo público com chave adequada e invalidação em alterações; nunca cache compartilhado para conteúdo privado sem isolamento. Não carregar todas as fotos ou resultados de uma vez, usar derivados, lazy loading e paginação. Evitar N+1 queries e medir planos de execução.

Proposta de metas iniciais, não SLA: busca filtrada p95 <= 1,5 s em dataset sintético 10 mil anúncios e 25 usuários concorrentes; APIs CRUD simples p95 <= 500 ms; pesquisa conversacional p95 <= 8 s para resposta inicial após eventual transcrição (medir separadamente); erros HTTP 5xx < 1% durante teste nominal; RPO <= 24 h e RTO <= 8 h como meta inicial de piloto, validados por restauração. Metas devem ser ajustadas com base em custo, risco e carga real. Testar 100 mil anúncios antes de expandir. CDN e processamento assíncrono são essenciais para mídia. Nenhuma capacidade prometida sem teste.

## 8. Disponibilidade, segurança e privacidade

Ambientes DEV/STAGING/PROD com projetos, credenciais, filas e buckets distintos. Dados sintéticos fora de produção. Secrets em gestão de segredos, ENV validada e rotacionável, sem commit. Chaves API com escopo mínimo, limites de requisição, tamanho de payload e custo. Credenciais de fornecedores exclusivamente server-side.

Backup diário inicial, retenção compatível com risco e capacidade; backup separado com acesso distinto, teste periódico documentado de restauração. Avaliar recuperação ponto-a-ponto antes da produção. Definir playbooks para incidente de dados, falha de fornecedor, importação incorreta, credencial comprometida, erro de agrupamento e contenção de custos. Logs estruturados e métricas com ID de requisição; não registrar conteúdo privado desnecessário ou segredos.

Definir mapeamento de dados e base de tratamento, retenção, exclusão/anonimização, contratos de operadores e transferências antes de produção. Revisão de LGPD e auditoria técnica independente antes de dados reais sensíveis. Verificar conteúdo de uploads, tamanho e MIME real; imagens derivadas sem metadados desnecessários; bucket privado por padrão até liberação. Testar XSS, funções server-side, SSRF de feeds, acesso horizontal/vertical, uso indevido de ferramentas de IA e isolamento em todos os canais.

## 9. CI/CD e definição de pronto

PR para branch protegida, revisão e checks obrigatórios: typecheck, lint, testes unitários, integração banco/migrações, testes RLS, e2e, detecção de segredos/dependências e build. Pipeline de staging; promoção controlada à produção e plano de rollback. Migrações compatíveis com versões em transição: expandir, migrar, contrair quando seguro. Testes de recuperação e rollback. Flags de funcionalidade para piloto, sem confundir flags com autorização.

Critérios do primeiro marco (Fundação):
1. Repositório, DEV local e CI iniciados; README documenta configuração sem segredos.
2. Cadastro/autenticação sintéticos e organizações/papéis mínimos funcionais.
3. Migrações básicas aplicadas, testes de isolamento A/B e papéis passam.
4. Rotas públicas e privadas de teste; acesso não autorizado recusado no backend.
5. Log seguro de alteração administrativa e monitoramento mínimo.
6. Configurações de armazenamento/filas abstratas; integração real somente com contas autorizadas.
7. Revisão técnica da modelagem, ameaças e permissões antes do módulo Imóveis.

## 10. Próximos entregáveis e decisões pendentes

1. Modelo lógico de dados e dicionário de entidades, com cardinalidades, restrições e histórico.
2. Matriz de permissões (papéis, ações e escopo) e casos de abuso.
3. Contratos de API e fluxos de estado detalhados.
4. Design system, protótipo responsivo e backlog com critérios de aceite.
5. Contas empresa, domínio e disponibilidade da marca; fornecedores e contratos de dados; escolha concreta de workers/observabilidade; custos de IA; políticas de prazo/benefícios; indicadores e testes de carga; requisitos de privacidade e plano de lançamento.

Nenhuma conta de nuvem, repositório remoto, banco ou código de produção foi criado por este documento. Decisões técnicas ainda sujeitas a validação são explicitamente propostas.

## Referências técnicas consultadas (25/12/2026)

1. Vercel, limites de funções: https://vercel.com/docs/functions/limitations
2. Supabase, filas: https://supabase.com/docs/guides/queues
3. Cloudflare, URLs pré-assinadas: https://developers.cloudflare.com/r2/api/s3/presigned-urls/
4. Supabase, Row Level Security: https://supabase.com/docs/guides/database/postgres/row-level-security
