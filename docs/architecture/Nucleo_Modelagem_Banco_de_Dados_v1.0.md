# NÚCLEO — Modelagem lógica do banco de dados
**Versão 1.0 — 25/12/2026**  
**Status:** especificação de engenharia para revisão, anterior às migrações SQL.  
**Referências internas:** Documento Mestre v1.5 e Arquitetura Técnica v1.0.  
**Banco proposto:** PostgreSQL gerenciado (Supabase), PostGIS para geografia.

## 1. Princípios

1. A plataforma é multi-tenant. Toda informação comercial privada tem organização proprietária explícita e autorização por membro/função.
2. Um imóvel físico não equivale a um anúncio. A identidade canônica é compartilhável somente por projeções públicas autorizadas; ofertas, condições e históricos pertencem ao anunciante.
3. O banco é a fonte de verdade. Índices de busca, caches, mídia, embeddings e relatórios derivados são reconstruíveis.
4. Reputação depende de interações verificáveis; benefícios dependem de estoque qualificado; créditos possuem ledger auditável.
5. Dados administrativos, identificadores pessoais, evidências, segredos de integração e documentos não fazem parte do catálogo público.
6. Toda operação assíncrona pode repetir; idempotência, restrições, transações e compensações são obrigatórias.
7. Contas de corretores e imobiliárias não recebem privilégios diretos de administração do banco. Nem mesmo JWT ou organização informada pelo navegador são suficientes para autorizar uma operação sem validação do vínculo e escopo.
8. O modelo abaixo é lógico, não uma migração pronta: os nomes/tipos físicos e RLS detalhadas serão revisados e testados antes de produção.

## 2. Visão de entidades e cardinalidades

    auth.users ── 1:0..1 ── profiles
         │
         └─ N:M ─ organization_memberships ─ N:1 ─ organizations
                                                     │
                                            1:N listings
                                                     │
                                N:1 canonical_properties
                                                     │
                                             property_locations
                                                     │
                           private provenance / match candidates

    organizations ── 1:N contacts ── 1:N buyer_requirements
           │                 │
           ├─ 1:N leads ─────┘
           │      └─ 1:N lead_events / interactions
           ├─ 1:N valuations ── 1:N valuation_comparables
           ├─ 1:N credit_accounts ── 1:N credit_ledger
           ├─ 1:N subscriptions / entitlements
           └─ 1:N import_runs ── 1:N import_items

    consumer ── verified_interaction ── 0:N reviews ── org OR professional

### Legenda e convenções
- PK: chave primária UUID opaco; FK: chave estrangeira; UQ: unicidade; NN: obrigatório.
- Timestamp em UTC (timestamptz); apresentação no fuso local. Moeda em centavos (bigint) e código ISO explícito. Medidas em numeric com unidade especificada. IDs externos sempre vinculados à fonte/organização.
- Campos comuns: id, created_at, updated_at; actor_id quando houver ação humana; status e deleted_at somente quando aplicável. Dados imutáveis (ledger, logs, eventos) usam created_at e correções compensatórias, nunca alteração retroativa.
- JSONB para payloads versionados, evidência estruturada e extensões controladas; não esconder FKs, valores críticos, autorização nem atributos pesquisáveis em JSONB.
- FK cross-tenant: usar vínculo composto (organization_id, id) quando uma entidade privada referencia outra privada; não permitir relação cruzada silenciosa.
- Escopo: [P] público somente por projeção; [O] organização; [U] usuário; [I] interno restrito. Tabelas são privadas por padrão mesmo quando parte de seus campos é publicável.

## 3. Identidade, organizações e habilitação

| Entidade | Campos principais (além dos comuns) | Restrições / escopo |
|---|---|---|
| profiles | user_id FK auth.users UQ, display_name, public_slug UQ opcional, avatar_id, state | [U]; dados privados em perfil separado |
| private_identities | profile_id UQ, protected_identifiers, encrypted_contacts, verification_state | [U/I]; acesso mínimo, retenção |
| organizations | kind COMPANY/INDEPENDENT, public_name, slug UQ, state, commercial_contact_public, attendance_mode | [O/P]; uma organização independente tem responsável |
| organization_memberships | organization_id, user_id, role_id, state, joined_at, revoked_at | [O/I]; UQ org+user; autorização só se ativa |
| roles / role_permissions | role_key, scope, permission_key | [I]; permissões explícitas e verificadas |
| professional_credentials | subject_profile_id OU subject_org_id, conselho/UF, registration_number, kind, state, last_checked_at, valid_until | [I]; exatamente um sujeito; normalizar registro |
| verification_checks | credential_id, provider, evidence_ref, outcome, checked_at, reviewer_id opcional | [I]; não colocar documentos no público |
| professional_profiles | profile_id, public_bio, professional_slug, visibility, specialties | [P]; somente consentido/autorizado |

Credenciais e situação da conta são diferentes: o anunciante pode preparar rascunhos, mas só publica quando habilitado. Estado de organização: pending, active, suspended, closed. Estado de credencial: pending, verified, expired, rejected, review_required. Processo automatizado de validação se houver fonte confiável; exceções revisadas. Não pressupor API de CRECI.

## 4. Imóveis físicos, ofertas e mídia

| Entidade | Campos principais | Restrições / escopo |
|---|---|---|
| canonical_properties | category, subtype, floor_area_m2, land_area_m2, bedrooms, suites, bathrooms, parking_spaces, condition, created_source, canonical_state | [I/P]; campos comuns normalizados e não negativos; estado canônico distinto do anúncio |
| property_locations | property_id UQ, country, uf, municipality_code, neighborhood, public_location, exact_geometry, exact_address_ref, precision_policy | [I/P]; ponto PostGIS SRID 4326, projeção pública conforme política |
| property_features | property_id, feature_key, typed_value, source, confidence, observed_at | [I/P]; catálogo de atributos e tipos; evitar duplicidade |
| listings | organization_id, property_id, responsible_member_id, purpose SALE/RENT, external_ref opcional, title, description, price_cents, currency, condominium_cents, iptu_cents, fee_period, state, visibility, source, availability_confirmed_at | [O/P]; oferta própria; preço > 0 quando informado; responsável da mesma org |
| listing_attributes | listing_id, organization_id, feature_key, typed_value, evidence/source | [O/P]; preserva informações específicas da oferta; conflitos não sobrescrevem canônico sem revisão |
| listing_authorizations | listing_id, organization_id, evidence_ref, state, valid_until | [O/I]; evidência privada; somente status apropriado publicável |
| listing_price_history | listing_id, organization_id, previous_price, new_price, source, observed_at | [O/I]; append-only; projeção histórica autorizada |
| listing_status_history | listing_id, status_from, status_to, reason, actor, occurred_at | [O/I]; append-only |
| media_assets | organization_id, storage_key, bucket_class, mime, bytes, sha256, validation_state, access_class | [O/I]; nunca expor chave privada; validação antes de liberação |
| listing_media | listing_id, organization_id, media_asset_id, display_order, is_cover, caption, publication_state | [O/P]; UQ listing+asset; ordem consistente |
| media_derivatives | media_asset_id, variant, object_key, width, height, mime | [O/P]; derivados autorizados, metadados desnecessários removidos |
| property_match_candidates | listing_id, candidate_property_id, scores, signals, model_version, decision, reviewed_by | [I]; confiança alta para autoagrupamento; incerto fica em revisão |
| property_identity_events | listing_id, from_property_id, to_property_id, source, reason, actor, occurred_at | [I]; auditoria, reversão de agrupamento |
| public_listing_projection | listing_id, property_id, public fields, public organization profile, public media variants, published_at | [P]; sem evidências, documentos, endereço exato restrito, contatos não autorizados |

Cardinalidade: imóvel 1:N anúncios; anúncio exatamente uma organização e um imóvel canônico (rascunho pode ficar pendente de associação); locação e venda são ofertas distintas do mesmo imóvel. Múltiplos anunciantes legítimos não são duplicidade indevida. Um imóvel não pode ser contabilizado diversas vezes na mesma carteira por ofertas redundantes. Definir com cuidado estoque qualificado quando uma mesma unidade está simultaneamente à venda e locação: proposta conta uma vez por organização, não duas.

Estados do anúncio: draft → processing → published; published ↔ paused; published → sold/rented/withdrawn/expired; review_required pode ser ocorrência paralela sem ocultação automática. Bloqueio por risco crítico documentado em estado restricted. Apenas publicada, disponível e autorizada entra no portal. Suspeitas ordinárias podem permanecer visíveis conforme regras aprovadas.

## 5. Compradores, preferências, leads e CRM

| Entidade | Campos principais | Restrições / escopo |
|---|---|---|
| consumer_preferences | user_id, search_intent_version, criteria, budget, consent_version | [U]; perfil privado; requisitos vs preferências |
| favorites | user_id, property_id | [U]; UQ user+property |
| saved_searches | user_id, normalized_filters, alert_enabled, cadence | [U]; consentimento e opt-out |
| contacts | organization_id, private_contact_ref, type BUYER/OWNER/TENANT, lifecycle_state, source | [O]; isolamento por org, duplicidade tratada internamente |
| contact_preferences | contact_id, organization_id, purpose, structured_criteria, budget_range, updated_at | [O]; compatibilidade somente com dados permitidos |
| leads | organization_id, listing_id, source, consumer_user_id opcional, contact_id opcional, assigned_membership_id, state, routing_mode, consent_reference | [O]; lead ao anunciante correspondente; não redistribuir sem autorização |
| lead_events | lead_id, organization_id, kind, event_time, actor, payload | [O]; append-only; métricas sem exposição pública |
| interactions | lead_id, organization_id, professional_profile_id opcional, consumer_user_id, type, evidence_status, happened_at | [O/I]; base de elegibilidade para avaliações |
| visits | lead_id, organization_id, scheduled_start, status, confirmation_source | [O]; dados privados |
| proposals | lead_id, organization_id, amount_cents, status, expires_at, private_ref | [O]; histórico e confidencialidade |
| acquisition_cases | organization_id, owner_contact_id, responsible_membership_id, stage, property_reference, next_action_at | [O]; gestão de angariações e exclusividade quando autorizada |
| match_results | organization_id, contact_id, eligible_property_or_listing_id, score, rationale, model_version, calculated_at | [O]; não expor cadastro privado ao anunciante concorrente |
| consent_events | subject_id, purpose, action, version, source, occurred_at | [U/I]; append-only; revogação registrada, sem supor consentimento como única base legal |

O CRM pode ser integrado, mas não precisa ser utilizado para captar lead por encaminhamento direto; nesse caso registrar evento de contato mínimo e consentido, sem inventar atendimento. Uma intenção de clique não basta por si só para reputação verificada.

## 6. Reputação e moderação

| Entidade | Campos principais | Restrições / escopo |
|---|---|---|
| review_eligibilities | consumer_user_id, interaction_id, subject_kind ORG/PROFESSIONAL, subject_id, status, evidence_level | [I]; UQ interação+sujeito+avaliador; elegibilidade verificável |
| reviews | eligibility_id UQ, author_id, subject_kind, subject_id, overall_score, rating_dimensions, public_comment, state, published_at | [U/I/P]; nota 1–5; dimensões tipadas; publicar somente texto moderado |
| review_responses | review_id, responder_id, body, state | [O/I/P]; resposta de sujeito autorizado |
| review_reports | review_id, reporter_id, reason, occurrence_id | [I]; limitar abuso |
| reputation_snapshots | subject_kind, subject_id, average, adjusted_score, count, recent_count, model_version, computed_at | [P]; separar score ordenação e média; baixa amostra identificada |

Verificar que sujeito profissional/imobiliária teve relação com a interação. Não permitir avaliar quem não participou. Não permitir compra de nota ou aumentar score por plano. Possibilitar contestação e direito de resposta com trilha. Entidades polimórficas subject_kind+subject_id exigem constraint/validação referencial específica; na implementação preferir colunas FK exclusivas ou relação de sujeitos normalizada para evitar referências inválidas.

## 7. Avaliação, inteligência e proveniência dos dados

| Entidade | Campos principais | Restrições / escopo |
|---|---|---|
| data_sources | kind OWN/PUBLIC/LICENSED, provider, license_ref, permitted_use, expiry, state | [I]; verificar direitos, finalidade e cobertura |
| market_observations | source_id, property_key opcional, observation_kind ASKING/TRANSACTION, observed_price, location_ref, observed_at, quality_flags | [I]; preço anunciado não é comprovante de transação |
| valuations | organization_id, requester_id, target_snapshot, method_version, state, estimated_low, estimated_mid, estimated_high, currency, confidence, rationale | [O]; snapshot imutável da entrada e método final |
| valuation_comparables | valuation_id, organization_id, observation_id, selected_features, adjustment, reason, snapshot_at | [O]; respeitar licença de reprodução e divulgação |
| valuation_reports | valuation_id, organization_id, media_asset_id, template_version, reviewed_by, state | [O]; não certificar automaticamente |
| ai_operations | organization_id opcional, actor_id opcional, task_type, model_provider, model_name, prompt_version, status, units, estimated_cost, latency, correlation_id | [O/I]; metadados minimizados; evitar texto pessoal bruto |
| search_sessions | consumer_user_id opcional, opaque_session_id, intent_version, structured_criteria, retention_until | [U/I]; minimizar e expirar; busca anônima não gera cliente privado |
| market_aggregates | geography, observation_period, measure, value, n, methodology_version | [P/O]; somente estatísticas autorizadas e suficientemente agregadas |

Não reproduzir conteúdo de fonte licenciada além do contrato. Usar apenas dados adequados e autorizados. Desconhecido permanece desconhecido. Busca, avaliação e relatórios não podem inventar características, imóveis, valores ou transações.

## 8. Planos, benefícios, créditos e indicação

| Entidade | Campos principais | Restrições / escopo |
|---|---|---|
| plans | plan_key, name, state, version, effective_date | [I/P]; versão e condições transparentes |
| benefit_rules | plan_id/rule_version, threshold, qualified_stock_definition, feature_key, allowance | [I/P]; faixas 10/30/75/150 propostas, não definitivas |
| subscriptions | organization_id, plan_id, provider_ref, state, period_start/end | [O/I]; estados consistentes com faturamento |
| entitlement_snapshots | organization_id, rule_version, qualified_stock, benefit_level, effective_at | [O/I]; recomputável e auditável |
| credit_accounts | organization_id, currency CREDIT, state | [O/I]; saldo derivado/consistente |
| credit_ledger | account_id, organization_id, movement_type GRANT/RESERVE/COMMIT/RELEASE/EXPIRE, amount, idempotency_key, operation_ref, occurred_at | [O/I]; append-only, atomicidade; sem saldo spendable negativo |
| referral_codes | organization_id, referrer_id, code UQ, state | [O/I]; não expor dados pessoais |
| referrals | referrer_org_id, referred_org_id UQ, activation_evidence, state, rule_version | [I/O]; sem autorreferência ou recompensa duplicada |
| referral_rewards | referral_id, ledger_movement_id, rule_version, state | [I/O]; uma recompensa idempotente por evento aprovado |

Avaliar crédito e vencimento por regras versionadas; compensação em caso de falha, limites e reservas evitando gasto concorrente. Recompensa apenas após ativação qualificada, não por simples registro. Implementar cobrança somente após decisão de provedor, modelo contábil e condições.

## 9. Integrações, operações e auditoria

| Entidade | Campos principais | Restrições / escopo |
|---|---|---|
| integrations | organization_id, provider, mode XML/API/CSV, config_ref, state, sync_policy | [O/I]; segredo externo, nunca no JSON público |
| source_listing_links | org_id, integration_id, external_id, listing_id, last_seen_at | [O]; UQ org+integration+external_id |
| import_runs | organization_id, integration_id, input_fingerprint, state, count_total/ok/error, created_at | [O/I]; idempotência e relatório |
| import_items | import_run_id, external_id, state, error_code, attempts, listing_id | [O/I]; retry limitado |
| occurrences | category, severity, linked_entity, organization_id opcional, state, reviewer, reason, evidence_ref | [I]; gestão por exceção |
| audit_events | actor_id, actor_type, org_id opcional, entity_type/id, action, correlation_id, occurred_at, minimized_metadata | [I]; append-only; acesso restrito e retenção |
| notifications | user_id, organization_id opcional, type, state, minimized_payload | [U/O]; respeitar preferências |
| privacy_requests | subject_id, category, state, deadline_ref, decision_evidence | [I/U]; processo controlado, sem exposição a terceiros |

Estados das tarefas: queued, running, retryable_error, failed, succeeded, cancelled. Estado de caso administrativo: opened, triaged, reviewing, resolved, appealed quando aplicável. Importações não apagam estoque indiscriminadamente em falha de origem; política explícita de indisponibilidade.

## 10. Índices e integridade

- Índices compostos (organization_id, state, created_at), (organization_id, assigned_member, state), (organization_id, external/source key) e índices nas FKs conforme consultas observadas.
- GiST em geografia autorizada; filtros de finalidade, categoria, preço, município e publicação; busca textual e vetorial versionada após teste. PostgreSQL é fonte de verdade; índice externo posterior não é autorização.
- UQ membership org+user, origem externa org+integração+ID, favorito user+property, elegibilidade de review, idempotency keys e recompensas. Constraints monetárias, dimensões, score, exclusividade de tipos e estados válidos.
- Publicação, mudanças de vínculo, ledger, transações compostas e auditoria em transação; jobs idempotentes. Exclusão física restrita; definir retenção e anonimização conforme finalidade e obrigação aplicável.
- Todo dado derivado documenta proveniência, instante e versão de metodologia.
- Query pública lê somente projeção pública validada; permissões e políticas inclusive para views e RPCs. Nunca usar filtro client-side como autorização.

## 11. Critérios de testes antes de produção

1. Usuário da organização A não lê, altera, exporta, pesquisa nem associa registros privados de B; testado por API, banco, RPC, mídia, busca, cache e ferramentas de IA.
2. Corretor com vínculo revogado perde acesso; usuário sem login só acessa projeções públicas.
3. Mesmo imóvel publicado por 3 empresas exibe 3 ofertas, sem preferência pela primeira; avaliações usam dados canônicos sem triplicar comparáveis.
4. Agrupamento indevido pode ser desfeito com restauração e auditoria; anúncio novo/alterado atualiza projeção.
5. Importação repetida não duplica ofertas; falha parcial reporta e reprocessa; não remove imóveis após feed vazio acidental.
6. Credencial inválida bloqueia publicação; suspeita ordinária cria ocorrência sem retirar indevidamente o anúncio.
7. Contato entregue apenas ao anunciante autorizado; avaliação exige elegibilidade e não pode ser repetida.
8. Créditos sob concorrência não ficam negativos; uma indicação só concede benefício uma vez.
9. Evidências, identificadores privados e arquivos temporários nunca saem pela interface pública; backups restaurados em ambiente isolado.
10. Testar os índices e consultas com dados sintéticos nas metas do documento de arquitetura.

## 12. Próximo passo

Transformar este modelo lógico em ERD detalhado e migrações PostgreSQL revisadas, com dicionário de campos completo, tipos, estados, constraints, RLS e testes automatizados. Antes disso, concluir **matriz de permissões e escopos** e pactuar os requisitos de privacidade, retenção, verificação e qualidade de dados. Não executar migrações em produção, criar contas ou importar clientes reais nesta fase.

Escolhas propostas ainda sujeitas à revisão: nomes físicos das tabelas, esquema de tipos, definição de estoque qualificado em casos simultâneos, opções de visibilidade de localização, regras de expiração, algoritmo de rating, política de sincronização e fornecedor de fila/worker. A especificação não representa banco implantado nem segurança comprovada.
