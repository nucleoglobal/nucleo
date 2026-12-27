# NÚCLEO — Backlog de engenharia
**Versão 1.0 | 25/12/2026 | Estado:** pronto para iniciar fundação local; itens pendentes de validação e configuração externa identificados.  
Base: Documento Mestre v1.5, Arquitetura Técnica v1.0, Modelagem Lógica v1.0, Matriz de Permissões v1.0 e Design System v1.0.

## 1. Método de execução

Cada tarefa tem ID estável, resultado, dependência e critério de aceite. Ordem por dependências, não por quantidade de telas. Status inicial: **a fazer**. Não marcar concluído até existir código/artefato verificável e teste pertinente. Prioridade P0: fundação, segurança e MVP piloto. P1: complementos do lançamento controlado. P2: expansão pós-piloto. Estimativas de tempo/custo não são assumidas no backlog: serão revisadas após a fundação e disponibilidade de contas/dados autorizados.

Para cada item: criar branch ou checkpoint local, revisar requisitos, implementar módulo isolado, testar e documentar, apresentar resultado, obter aprovação de mudança de escopo quando necessária. Commits sem segredos. Não contratar serviços, publicar em produção ou iniciar importação real sem autorização e controles adequados.

## 2. Marco A — Fundação técnica

| ID | Pri. | Tarefa / resultado | Dep. | Critério de aceite |
|---|---|---|---|---|
| A01 | P0 | Criar workspace local, repositório, README e estrutura modular | — | Estrutura reproduzível, ignore de segredos, instruções de execução e docs preservados |
| A02 | P0 | Inicializar Next.js/React/TS, workspace e configuração tipada | A01 | Build e typecheck passam; dependências fixadas; app local mínimo |
| A03 | P0 | Configurar lint, formatação, testes e CI | A02 | Pipeline local/CI executa verificações e falha quando teste falha |
| A04 | P0 | Finalizar ADRs de fronteiras, ameaças, ambientes e segredos | A01 | Fluxos, exposições, incidentes e responsáveis descritos; sem credenciais no código |
| A05 | P0 | Configurar DEV local com Postgres/Supabase e estratégia de migrações | A02,A04 | Banco local inicializa; migrações versionadas e reversão/testes documentados |
| A06 | P0 | Implementar identidade, organizações, memberships e papéis base | A05 | Dados sintéticos com org A/B, papéis e estados; constraints consistentes |
| A07 | P0 | Autenticação, autorização server-side, RLS e permissões básicas | A06 | Testes positivos e negativos A/B, revogação, acesso anônimo e perfil privilegiado |
| A08 | P0 | Auditoria, erros, request ID, observabilidade mínima | A07 | Eventos sensíveis registrados sem segredos; erro retorna estado correto |
| A09 | P0 | Abstrações de storage, fila, adaptador IA, limites | A02,A04 | Interfaces testáveis com mocks locais; nenhum acesso real necessário |
| A10 | P0 | Gate fundação | A01–A09 | Build, CI, migrações, auth e isolamento passam; pendências documentadas |

## 3. Marco B — Design system e estrutura de navegação

| ID | Pri. | Tarefa / resultado | Dep. | Critério de aceite |
|---|---|---|---|---|
| B01 | P0 | Tokens, tipografia, temas dark/light e motion reduzido | A02 | Componentes respeitam tokens, contraste testado, preferência de tema preservada |
| B02 | P0 | Botões, campos, diálogos, tabelas, badges, loading/empty/error | B01 | Estados, foco, teclado, responsividade e ações testados |
| B03 | P0 | Shell público, Pro e Admin separados | B02,A07 | Rotas, menus, organização atual e guardas de acesso; mobile sem overflow |
| B04 | P0 | Catálogo de componentes e protótipo inicial do hero conversacional | B02 | Prototipado com dados sintéticos rotulados, input e botões funcionais |
| B05 | P1 | Testes visuais, revisão de identidade, temas e acessibilidade | B01–B04 | Capturas desktop/mobile e auditoria de acessibilidade documentadas; identidade original |

## 4. Marco C — Onboarding, equipe e segurança

| ID | Pri. | Tarefa / resultado | Dep. | Critério de aceite |
|---|---|---|---|---|
| C01 | P0 | Cadastro, recuperação de acesso e organização profissional | A07,B03 | Fluxos seguros, validação e estados de conta |
| C02 | P0 | Habilitação CRECI, empresa/identidade e fila de exceções | C01 | Adaptador oficial/validação autorizada quando disponível; unverificado prepara rascunho, não publica |
| C03 | P0 | Equipe, convite, papéis padrão e personalizados | A07,C01 | Convites com expiração e revogação; proprietário delega sem elevar acima do permitido |
| C04 | P0 | Permissões granulares e escopos own/assigned/team/org | C03 | Regras por ação; controles servidor, banco e teste cross-tenant |
| C05 | P0 | Políticas de aprovação direta/obrigatória/negada | C04 | Pedido, comparação antes/depois, versionamento, recusa e auditoria; sem mudança pública antes de aprovação |
| C06 | P0 | Administração interna, MFA e acessos restritos | A07,A08 | Papéis internos separados; suporte sem acesso universal; eventos auditados |
| C07 | P0 | Portão segurança de onboarding | C01–C06 | Verificação, autorização, elevação, revogação e aprovação testadas |

## 5. Marco D — Imóveis, ofertas, mídia, importação e publicação

| ID | Pri. | Tarefa / resultado | Dep. | Critério de aceite |
|---|---|---|---|---|
| D01 | P0 | Migrações de imóvel canônico, localização, características e ofertas | A05,A07 | Cardinalidades, moeda, tipos, constraints, índices, RLS e dados sintéticos |
| D02 | P0 | Cadastro/edição de anúncios por categoria | D01,C04,B03 | Formulário dinâmico, validação, rascunho e edição autorizada |
| D03 | P0 | Mídia privada temporária, upload autorizado, validação e derivados | D02,A09 | Sem segredos no cliente; imagens públicas só após processamento; formatos e limites |
| D04 | P0 | Estados de oferta, autorização de anúncio, histórico de preço | D01,C05 | Alteração com política; despublicação, vendido/locado, rastreabilidade |
| D05 | P0 | Deduplicação e identidade canônica | D01,D03 | Confiança alta agrupa; incerteza revisão; nenhuma preferência do primeiro; reversão auditada |
| D06 | P0 | Publicação automatizada e projeção pública | D04,D05,C02 | Ofertas habilitadas e autorizadas publicam; risco crítico contido; suspeita ordinária ocorrência |
| D07 | P0 | Importador XML com jobs idempotentes | D01,D03,A09 | Validação XML/SSRF/XXE, lotes, retry, relatório; importação repetida não duplica |
| D08 | P1 | CSV/Excel, sincronização e integração API | D07 | Mapeamento aprovado; erros por item; feed incompleto não apaga estoque |
| D09 | P0 | Carteira, qualidade, exclusividade/autorizações e fila interna | D02,D04 | Busca e filtros por escopo, estados reais, aprovação configurável |
| D10 | P0 | Gate imóveis | D01–D07,D09 | Importação sintética, agrupamento/reversão, RLS e publicação passam |
| D11 | P0 | Hub de integração com portais externos: adaptadores, configuração e escolha de anúncios | D06,D07,A09 | Contratos e documentação por portal; credenciais por organização; seleção explícita, feed/API autorizado |
| D12 | P0 | Sincronização de anúncios e retirada, fila, status e diagnóstico por canal | D11,D04 | Preços, fotos, disponibilidade, remoção, retries idempotentes, falhas visíveis, sem apagar estoque por erro de fornecedor |
| D13 | P0 | Recepção multicanal de leads no Núcleo Flow e CRM | D11,G02 | Origem, anunciante, evento idempotente, autenticação do canal, autorização e isolamento; roteamento sem duplicação |
| D14 | P0 | Homologação das integrações prioritárias | D11–D13 | Integração real autorizada no escopo aprovado; publicação, atualização, retirada e recepção de leads onde disponível; lista de portais homologados |

## 6. Marco E — Portal e busca inteligente

| ID | Pri. | Tarefa / resultado | Dep. | Critério de aceite |
|---|---|---|---|---|
| E01 | P0 | Busca filtrada e geográfica PostGIS | D01,D06 | Cursor, critérios validados, índices, projeção pública e teste de resultados |
| E02 | P0 | Home, resultados, filtros, mapa/lista responsivos | E01,B04 | Pesquisa real sobre dataset sintético; mudança de filtros, estados vazios e erro |
| E03 | P0 | Página de imóvel, galeria e lista de anunciantes | D06,E02 | Todas ofertas legítimas, preços/condições e ordenação; informação restrita não exposta |
| E04 | P0 | Busca conversacional texto, intenção estruturada e ranking explicado | E01,A09 | Sem imóveis inventados; fallback filtro; dados desconhecidos identificados |
| E05 | P0 | Captura por voz, transcrição e revisão | E04 | Permissão explícita, cancel, fallback digitado, informação de processamento |
| E06 | P1 | Favoritos, pesquisas salvas e alertas opt-in | A07,E03 | Dados próprios; revogação/opt-out e privacidade |
| E07 | P1 | SEO de páginas úteis, sitemap, metadata e otimização | E02,E03 | Apenas conteúdo válido indexável, sem duplicação vazia; canonical apropriado |
| E08 | P0 | Gate portal | E01–E05 | E2E, mobile, acessibilidade, sem dados privados, teste nominal de busca |
| E09 | P0 | Site próprio integrado por imobiliária, identidade e domínio/subdomínio | D06,C04,B03,J01 | Configuração autorizada, identidade e contatos próprios; verificação de domínio, tenant correto e cache isolado |
| E10 | P0 | Catálogo, busca, fichas de imóveis e SEO do site da imobiliária | E09,E01,E03 | Somente ofertas públicas autorizadas da organização; atualização e retirada sincronizadas, responsividade e SEO |
| E11 | P0 | Formulários e contato do site próprio integrados ao Núcleo Flow | E09,G01,G02 | Origem e roteamento corretos, autorização do usuário, antiabuso e ausência de vazamento entre imobiliárias |
| E12 | P0 | Homologação do site próprio | E09–E11 | Testes de domínio, isolamento, mídia/cache, atualização, retirada e conversão de leads; site funcional no piloto comercial |

## 7. Marco F — Inteligência imobiliária

| ID | Pri. | Tarefa / resultado | Dep. | Critério de aceite |
|---|---|---|---|---|
| F01 | P0 | Adaptador IA, tools, autorização, medição e limites | A09,A07 | Modelo substituível, dados mínimos, quota, bloqueio de ferramenta não permitida |
| F02 | P0 | Fontes híbridas, proveniência, licenças e observações | D01 | Fonte aprovada, preço anunciado/negociado distintos, não inventar registros |
| F03 | P0 | Avaliação rápida com comparáveis e faixa estimada | F02,D05 | Pipeline determinístico/estatístico, dedup, evidências e insuficiência explícita |
| F04 | P1 | Comparativo avançado e relatório personalizado revisável | F03,B02 | Dados/versão/metodologia; distinção estimativa/laudo; exportação autorizada |
| F05 | P0 | IA de anúncios com revisão do usuário | F01,D02 | Título/descrição baseados no imóvel; sem alterar características sem autorização |
| F06 | P1 | Market intelligence agregado e oportunidades | F02,F03 | Proveniência, n e período, limitações, privacidade; sem inferência de venda apenas por retirada |
| F07 | P1 | Avaliar precisão, segurança, latência e custo de IA | F01–F06 | Dataset sintético/validado, testes contra prompt injection e vazamento, métricas e revisão |

## 8. Marco G — Leads, reputação e CRM modular

| ID | Pri. | Tarefa / resultado | Dep. | Critério de aceite |
|---|---|---|---|---|
| G01 | P0 | Contato direto e modo inteligente por organização | C04,E03 | Contato ao anunciante; alterações de modo preservam histórico; consentimento adequado |
| G02 | P0 | Lead, eventos, distribuição e inbox | G01,C04 | Atribuição autorizada, isolamento, status e auditoria |
| G03 | P1 | Clientes, preferências, funil, visitas e propostas | G02 | Escopos, fluxo de estados, histórico, confirmação e dados minimizados |
| G04 | P1 | Angariações e tarefas comerciais | D09,G03 | Pipeline, lembretes autorizados, responsável, próxima ação |
| G05 | P1 | Match comprador-imóvel | G03,E01,F01 | Usa somente dados autorizados, score explicável e sem exposição cross-tenant |
| G06 | P0 | Perfis profissionais/empresas e selos | C02,E03 | Selos correspondem a verificação; sem dados privados |
| G07 | P0 | Elegibilidade, notas, avaliações e resposta/moderação | G01,G06 | Interação comprovada, conta, antiabuso, avaliação única, direito de resposta |
| G08 | P0 | Reputação ajustada e ordenação de anunciantes | G07,E03 | Amostra pequena tratada; anúncios pagos não alteram nota; transparência e empate |
| G09 | P0 | Gate atendimento/reputação | G01,G02,G06–G08 | Fluxos E2E, avaliações falsificadas recusadas, isolamento |

## 9. Marco H — Benefícios, créditos e monetização

| ID | Pri. | Tarefa / resultado | Dep. | Critério de aceite |
|---|---|---|---|---|
| H01 | P0 | Estoque qualificado e benefícios por regras versionadas | D06,D09 | Não contar duplicação intra-org; regras e tolerância explícitas |
| H02 | P0 | Ledger, reserva, confirmação, estorno, expiração e quotas | H01,F01 | Atomicidade, idempotência, sem saldo negativo; testes concorrentes |
| H03 | P0 | Painel benefícios, créditos e consumo da IA | H02,B02 | Saldo confiável, custo estimado e operações conferíveis |
| H04 | P1 | Programa de indicação qualificada | H01,H02,C01 | Recompensa somente ativação verificada, antifraude, uma vez por evento |
| H05 | P1 | Planos premium, provedor de cobrança e webhooks | H02 | Consentimento de contratação, limites, idempotência, falhas e cancelamento |
| H06 | P2 | Publicidade identificada e relatórios premium | H05,E03 | Diferenciação clara, não interfere ocultamente na reputação/compatibilidade |
| H07 | P0 | Gate consumo e benefícios | H01–H03 | Custos e quotas testados com simulação; parâmetros comerciais explícitos e revisados |

## 10. Marco I — Administração, segurança e operação

| ID | Pri. | Tarefa / resultado | Dep. | Critério de aceite |
|---|---|---|---|---|
| I01 | P0 | Painel incidentes, ocorrências e filas de exceção | C06,D06 | Severidade, atribuição, motivo, evidências, recurso e histórico |
| I02 | P0 | Moderação de anúncios, agrupamentos e avaliações | I01,D05,G07 | Revisar/reverter com autorização, sem manipulação comercial |
| I03 | P0 | Monitoramento jobs, IA, tráfego, custo e alertas | A08,A09,F01 | Metadados minimizados; falhas, backlog e custo alertados |
| I04 | P0 | Backups, restauração e runbooks | A05,A04 | Recuperação testada em isolado; RPO/RTO medidos |
| I05 | P0 | Privacidade, retenção, acesso/exclusão e incidentes | A07,A04 | Fluxos documentados, teste e revisão especializada antes de dados reais |
| I06 | P0 | Testes de autorização, auditoria independente e hardening | C07,D10,E08,G09,H07,I01–I05 | Sem risco crítico aberto; isolamento de DB/API/mídia/cache/IA verificado |
| I07 | P0 | Testes de carga, acessibilidade e dispositivos | E08,B05,I03 | Dataset 10k/100k sintético, metas medidas, gargalos registrados/corrigidos |
| I08 | P0 | Gate homologação | I06,I07 | Testes, rollback, alertas, recuperação e critérios de piloto aprovados |

## 11. Marco J — Piloto e evolução

| ID | Pri. | Tarefa / resultado | Dep. | Critério de aceite |
|---|---|---|---|---|
| J01 | P0 | Resolver marca/domínio, titularidade e contas de empresa | A04 | Decisões e acessos autorizados; nenhuma assinatura sem aprovação |
| J02 | P0 | Configurar staging e produção separados | A10,J01 | Credenciais separadas; sem dados reais em testes; deploy e rollback testados |
| J03 | P0 | Selecionar fontes de dados, workers, mapas e monitoramento | F02,A09,J01 | Contratos/licenças, custos e limites confirmados |
| J04 | P0 | Operação piloto privada com parceiros autorizados | I08,J02,J03 | Termos/privacidade, suporte, onboarding e ferramentas base funcionando |
| J05 | P0 | Validar qualidade e metas de aquisição/uso | J04 | Consumidores, estoque único, bugs, custo IA, conversão e retenção medidos |
| J06 | P0 | Lançamento público regional controlado | J05,D14,E12 | Critérios técnicos/comerciais aprovados; sem riscos críticos; suporte e alertas |
| J07 | P1 | Aquisição orgânica e programa de indicação ativo | J06,E07,H04 | Páginas úteis indexáveis e recompensas antifraude validadas |
| J08 | P2 | Expansão regional, lançamentos especializados e serviços futuros | J06,J05 | Nova região/vertical validada e dependências comerciais/regulatórias satisfeitas |

Nota: gates representam checkpoints, não uma obrigação de lançar todo P1 antes do piloto. Dependências P1 específicas podem ser reduzidas para um piloto privado por decisão registrada, sem dispensar autenticação, autorização, segurança, verificação de dados ou requisitos de privacidade.

## 12. Definição de pronto e primeira execução

- Critério de aceite comprovado por testes e verificações; código e docs versionados; revisão de dependências e segredos; erros e estados vazios tratados.
- Segurança e performance são verificadas continuamente, não apenas no marco I.
- Checkpoint de entrega com lista de testes executados, limitações e próxima tarefa. Não confundir interface demonstrativa com serviço implantado.
- Primeiro sprint: A01–A04. Construir repositório local independente, configuração, application skeleton e pipeline mínimo. Depois A05–A08 para banco, autenticação e autorização. Somente então dados profissionais.
- Decisões pendentes: nome/domínio, custos e políticas finais dos benefícios, fonte autorizada de dados/CRECI, provedor de mapa/voz/worker, política de privacidade, retenção, licenças, fornecedor de cobrança, evidências de desempenho. Não bloquear desenvolvimento local com mocks quando decisão externa ainda não é necessária.

Nenhum item foi executado por este documento. Próxima ação concreta: **A01 — inicialização do workspace e repositório local**, sem publicação, sem contas pagas e sem credenciais reais.

### Checkpoint comercial
Na apresentação, demonstrar a integração CRM + portal + Flow + sites próprios como proposta central do Núcleo. Ambição: ser referência de qualidade e busca imobiliária em Curitiba e reduzir gradualmente a dependência de vários portais pagos. Preservar integrações externas e liberdade de escolha, validar a economia e qualidade de leads via piloto antes de promessas comerciais.

### Priorização de 25/12/2026
- Avaliação pública: protocolo de recebimento; estimativa interna, retorno posterior pelo Núcleo.
- G07–G08: próxima etapa, reputação verificada com moderação e prevenção de abuso.
- Atendimento: WhatsApp manual a partir do telefone do lead autorizado; não desenvolver chatbot automático.
- G05 (compatibilização inteligente) e homologação de portais externos: adiados.

### Checkpoint reputação
Módulo 043 implementa G07–G08 com avaliações vinculadas à interação real no CRM, perfis públicos com média e distribuição, classificação ajustada, resposta e denúncia, fila compacta exclusiva do fundador MFA. Validação: testes automatizados de código e builds dos dois aplicativos; suíte SQL 43 cobre elegibilidade, identidade do autor, duplicidade, moderação e retirada. Aplicar apenas após execução bem-sucedida do db:test local; homologação de interface com dados reais ainda pendente.

## SEO e aquisição orgânica (requisito de lançamento)

Implementar e homologar a política de SEO do portal antes de lançamento público; prioridade permanente. Ver [SEO e aquisição orgânica](../architecture/seo.md). Não indexar ambientes locais, contas, CRM ou Núcleo Control.

### Busca geográfica
Fase 1: mapa de imóveis na página Explorar, coordenadas públicas aproximadas, revisão por profissional, integração aos filtros e Flow. Ver docs/architecture/property-map.md. Portões de lançamento: homologação SQL, SDK local, chave restrita, licença comercial adequada e cobertura Curitiba. Fase 2: PostGIS, pesquisa por polígono, agregações escaláveis, cobertura de geocodificação, pontos de interesse e satélite.

### Priorização de 26/12/2026
- Concluir homologação geográfica com catálogo de teste isolado, dispositivos físicos e cobertura de localização dos imóveis; preservar opção de publicação sem endereço preciso.
- Evoluir busca geográfica com seleção de regiões no mapa, pinos agrupados, controle de custo e opção de satélite após validação do fornecedor comercial.
- Próximas verticais de negócio: captação de Home Equity e financiamento, com consentimento, pipeline segregado no Control, responsáveis, histórico e mensuração de conversão. Não presumir bancos contratados, aprovação de crédito ou comissões realizadas.
- Antes do piloto: domínio e HTTPS, notificações transacionais, políticas de privacidade, recuperação de conta, testes de permissões, observabilidade, backup/restauração e SEO conforme gates de produção.
