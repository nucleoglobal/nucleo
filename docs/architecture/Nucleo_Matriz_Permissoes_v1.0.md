# NÚCLEO — Matriz de permissões e governança
**Versão 1.0 | 25/12/2026 | Estado:** especificação para implementação e revisão.  
**Base:** Documento Mestre v1.5, Arquitetura Técnica v1.0, Modelagem Lógica v1.0 e requisito aprovado nesta etapa: o proprietário da imobiliária define administradores, direitos individuais e fluxos internos de aprovação.

## 1. Modelo de autorização

RBAC (papéis) + permissões granulares com escopo + políticas de aprovação por organização. O proprietário da imobiliária configura sua equipe, sem necessidade de intervenção do Núcleo. Papéis padrão aceleram onboarding; papéis personalizados e exceções individuais permitem adaptação ao modelo operacional de cada empresa. A aplicação valida autorização no servidor e o banco aplica controles de acesso/RLS. Esconder um botão não constitui segurança.

Separar três perguntas:
1. A pessoa pode acessar a entidade dentro de sua organização e escopo?
2. Pode executar a ação específica?
3. A ação necessita de aprovação interna de outro membro antes de produzir efeito?

Aprovação interna da imobiliária não equivale à aprovação pela equipe Núcleo. Depois da aprovação interna (se exigida), publicação passa apenas pela automação e supervisão por exceção já aprovadas no Documento Mestre. A identidade profissional, o anúncio e sua autorização devem atender às condições da plataforma independentemente dos poderes internos.

## 2. Perfis padrão

| Perfil | Escopo e responsabilidade padrão |
|---|---|
| Proprietário da organização | Controle da própria empresa, usuários, funções, políticas, assinaturas, integrações e dados privados autorizados |
| Administrador da imobiliária | Administração delegada dentro da organização; não recebe poder de transferir propriedade por padrão |
| Gerente comercial | Equipe e funil atribuídos; aprovação quando concedida; gestão de imóveis e anúncios conforme política |
| Corretor associado | Carteira própria ou atribuída; ações concedidas pela imobiliária; vinculação e publicação conforme regra |
| Assistente/operacional | Cadastro e revisão de informações delegadas; sem publicação, preço ou exportação por padrão |
| Financeiro | Faturamento, assinatura, créditos e extratos conforme atribuição; sem acesso automático à carteira de clientes ou documentos |
| Corretor autônomo | Proprietário de sua organização independente; habilitação profissional e regras do Núcleo continuam aplicáveis |
| Consumidor | Própria conta, busca pública, favoritos, alertas, solicitações e avaliações elegíveis |
| Núcleo — suporte | Informações mínimas necessárias ao ticket, com acesso limitado e auditado |
| Núcleo — moderação | Ocorrências, denúncias, verificações e ações de contenção conforme função |
| Núcleo — financeiro | Faturamento da plataforma e suporte associado, sem acesso geral a clientes privados |
| Núcleo — segurança/admin | Controle de plataforma por privilégios explícitos, MFA e auditoria; acesso emergencial justificado, temporário e revisável |

O proprietário é a autoridade operacional da própria empresa, não dono dos dados de outras empresas ou dos dados pessoais em qualquer circunstância. Transferência de propriedade e retirada do último proprietário exigem proteção especial. Administradores não podem conceder permissões acima do limite delegado.

## 3. Escopos de registros

- OWN: criado ou pertencente ao próprio usuário quando aplicável.
- ASSIGNED: atribuído à pessoa ou equipe por vínculo válido.
- TEAM: equipe sob gestão autorizada.
- ORGANIZATION: organização atual, nunca todas as empresas.
- PUBLIC: projeção pública validada.
- SELF: próprio perfil/conta.
- PLATFORM_RESTRICTED: operações internas específicas e auditadas.

A mesma ação pode ter escopo diferente por organização. Ex.: um corretor pode editar preço de seus anúncios, mas não da carteira de colegas. Ex.: um gerente pode visualizar o funil de sua equipe, sem acesso ao financeiro da empresa.

## 4. Matriz padrão (configurável)

Legenda: S = padrão permitido dentro do escopo indicado; D = dependente de delegação; N = padrão negado. Proprietário/Admin/Gerente/Corretor/Assistente/Financeiro. Restrições da plataforma e regras de aprovação sempre prevalecem. Um perfil padrão é ponto de partida, não limite de funcionalidades.

| Ação / chave proposta | Proprietário | Admin | Gerente | Corretor | Assistente | Financeiro |
|---|---|---|---|---|---|---|
| org.read / configurações próprias | S | S | D | D | D | D |
| org.update | S | D | N | N | N | N |
| membership.invite / convidar membro | S | D | N | N | N | N |
| membership.assign / alterar função de membros | S | D | N | N | N | N |
| membership.revoke / remover membro | S | D | N | N | N | N |
| role.manage / criar função personalizada | S | D | N | N | N | N |
| grant.manage / conceder direitos | S | D | N | N | N | N |
| policy.manage / configurar aprovações | S | D | N | N | N | N |
| ownership.transfer | S* | N | N | N | N | N |
| property.read / consultar carteira interna | S org | S org | S equipe | S próprios/atribuídos | D | N |
| listing.create / criar rascunho | S | S | S | S | D | N |
| listing.edit_content / título, descrição | S | S | S equipe | S próprios/atribuídos | D | N |
| listing.edit_price / alterar valor | S | D | D | D | N | N |
| listing.edit_terms / condições comerciais | S | D | D | D | N | N |
| listing.media.manage | S | S | S equipe | D | D | N |
| listing.publish / publicar ou solicitar | S | D | D | D | N | N |
| listing.pause / despublicar | S | D | D | D | N | N |
| listing.mark_sold_rented | S | D | D | D | N | N |
| listing.archive | S | D | D | N | N | N |
| listing.transfer_assignment | S | D | D | N | N | N |
| listing.authorization.manage | S | D | D | D | D | N |
| import.run / XML e planilha | S | D | D | N | D | N |
| integration.manage | S | D | N | N | N | N |
| approval.decide / decidir solicitações | S | D | D | N | N | N |
| crm.contact.read | S org | D | S equipe | S próprios/atribuídos | D | N |
| crm.contact.create/update | S | D | S equipe | S próprios/atribuídos | D | N |
| crm.contact.export | S* | D* | D* | N | N | N |
| crm.lead.assign | S | D | D equipe | N | N | N |
| crm.lead.update | S | D | S equipe | S próprios/atribuídos | D | N |
| crm.visit.manage | S | D | S equipe | S próprios/atribuídos | D | N |
| crm.proposal.manage | S | D | S equipe | D | N | N |
| crm.acquisition.manage | S | D | S equipe | D | D | N |
| valuation.run / pedir avaliação IA | S | D | S | S | D | N |
| valuation.report.export | S | D | S | D | D | N |
| reputation.respond / responder avaliação da empresa | S | D | D | N | N | N |
| benefits.view | S | D | D | D | N | D |
| credits.consume | S | D | D | D | D | N |
| billing.view / consultar plano/cobranças | S | D | N | N | N | S |
| billing.manage / contratar plano ou créditos | S* | D* | N | N | N | D* |
| audit.read / consultar trilha da empresa | S | D | D equipe | N | N | D financeiro |

* Ações sensíveis sujeitas a autenticação reforçada, regras de privacidade/necessidade, limites de delegação e trilha de auditoria. Exportação de dados pessoais não constitui permissão irrestrita: conferir finalidade, escopo, autorização e ocultação de dados desnecessários. Exclusão definitiva de dados não é um botão comum; usar arquivamento e política de retenção/privacidade. Direitos de leitura não implicam escrita e direitos de edição de conteúdo não implicam alteração de preço.

## 5. Fluxos de aprovação configuráveis pela imobiliária

O proprietário decide por ação e por papel/membro quando necessário:
- publicação inicial;
- alteração de preço;
- alteração de condições comerciais;
- despublicação/arquivamento;
- marcação de vendido/locado;
- alteração de atribuição;
- ações adicionais identificadas no desenvolvimento.

Modos:
- Direto: quem tem permissão executa sem aprovação interna.
- Requer aprovação: quem tem permissão de solicitar cria pedido; a versão pública/efetiva não muda até aprovação.
- Não permitido: usuário não pode solicitar aquela ação sem delegação.

Exemplo: corretor cadastra imóvel de R$ 650 mil; política de publicação exige aprovação de administrador; rascunho e mídia ficam privados até decisão. Após aceite, sistema automatizado publica ou agrupa conforme confiança. Se preço muda de R$ 650 mil para R$ 620 mil e a política exige aprovação, oferta pública segue a R$ 650 mil até decisão. Não mostrar preço pendente no portal. Campos independentes podem ter fluxos distintos.

Aprovação registrada com autor, ação, entidade, estado anterior/proposto, versão da entidade, justificativa, política vigente, aprovador, data e desfecho. Não permitir reuso indefinido de aprovação ou alteração da proposta depois de aprovada. Se versão alvo mudar, reavaliar e pedir nova aprovação. Autoaprovação vedada quando a política exige segregação de funções; proprietário pode optar por modo direto ou configuração de exceção explícita, rastreável e sem burlar controles da plataforma.

## 6. Configurações de equipe — experiência

Núcleo Pro > Gestão > Equipe e permissões:
- Convites por e-mail, com função e escopo antes de aderir; validade e revogação.
- Lista de membros, situação, função, permissões individuais e última atividade pertinente.
- Criar função clonando um template; editar por categoria com descrição do impacto.
- Conceder/revogar direitos específicos; escopo próprios, atribuídos, equipe ou organização.
- Configurar aprovação de publicação/alteração de preço e outros fluxos.
- Fila de aprovações interna, motivos, comparação antes/depois e histórico.
- Visualização "o que este usuário pode fazer" calculada pelo backend.
- Remover membro encerra autorização; reatribuir registros quando necessário.
- Não compartilhar credenciais; usuário tem identidade individual e sessão própria.

## 7. Complementos ao modelo lógico

| Entidade proposta | Campos e regras |
|---|---|
| permission_definitions | key UQ, domain, action, scope_options, risk_level |
| organization_roles | id, organization_id, role_name, base_template_key, state; UQ org+nome |
| organization_role_permissions | org_id, role_id, permission_key, scope; FK composta protege tenant |
| membership_permission_overrides | org_id, membership_id, permission_key, effect ALLOW/DENY, scope, granted_by, expires_at |
| approval_policies | org_id, action_key, target_role/membership opcional, mode DIRECT/REQUIRED/DENIED, approver_scope, version, state |
| approval_requests | org_id, entity_type/id, action_key, initiated_by, before_snapshot, proposed_change, base_version, policy_version, state, decided_by, reason, timestamps |
| organization_invitations | org_id, email_ref, role_id, inviter, token_hash, expires_at, state |
| delegated_grant_limits | org_id, delegator_membership_id, permission_key, scope ceiling, can_delegate |
| audit_events | actor, org, action, target, old/new minimal metadata, correlation_id; append-only |

IDs, unicidade, status e FK de organização conforme modelagem v1.0. Não armazenar token de convite em texto aberto. Mudança de função/permissionamento invalida cache e deve ser observada em novas requisições; acesso revogado não persiste por JWT desatualizado. Aprovação e atualização do anúncio numa transação ou job idempotente com checagem da versão. Regras deny prevalecem no escopo aplicável; escopos e tetos de delegação não se ampliam por combinação inesperada.

## 8. Testes de aceite

1. Proprietário convida administrador, define papéis personalizados e concede direito de editar preços a corretor específico.
2. Corretor com edição de descrição, sem preço, não consegue alterar preço por UI, API, exportação/importação ou acesso direto ao banco.
3. Corretor A edita seus imóveis e não os de B quando escopo é próprio; gerente só acessa equipe autorizada.
4. Política direta publica automaticamente após controles do Núcleo; política requerida gera rascunho/pedido, sem anúncio público antes do aceite.
5. Pendência de preço não altera valor público até aprovação. Alteração concorrente torna pedido obsoleto.
6. Administrador não eleva a si mesmo acima de privilégios delegados, não concede acesso cross-tenant, não retira último proprietário e não transfere propriedade.
7. Usuário removido ou permissão expirada não continua autorizado em sessão existente.
8. Aprovação, recusa, mudança e publicação têm log de auditoria.
9. Reputação, publicidade, integração e busca não vazam dados privados ao consumidor.
10. Workers, importação e IA respeitam a mesma política e escopo; não existe caminho alternativo de bypass.
11. Administrador interno do Núcleo tem papéis separados, MFA, registro de ações e acesso excepcional mínimo.
12. Nenhum perfil padrão ou personalizado pode desativar exigência de habilitação profissional, controles antifraude, segurança, consentimento ou privacidade da plataforma.

## 9. Pendências de implementação

Mapear todos os endpoints, ações e entidades à matriz; definir padrões finais com imobiliárias piloto; implementar migrações, RLS e testes automatizados; detalhar controle de squads/equipes e delegação temporária conforme necessidade. O nome Kenlo é referência funcional de mercado mencionada pelo usuário, não autorização para copiar interface, código ou design. A especificação foi criada de forma original; não foi realizada auditoria funcional do Kenlo.

Este documento não representa controle de segurança já implementado. As permissões e políticas só serão consideradas válidas após testes negativos e positivos em homologação.
