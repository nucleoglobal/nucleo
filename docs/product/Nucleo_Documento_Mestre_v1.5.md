# NÚCLEO
## Documento mestre de produto e arquitetura — v1.5
**Data:** 25/12/2026 • **Estado:** planejamento, anterior à implementação  
**Posicionamento:** O mercado imobiliário, conectado pela inteligência.

> Registro consolidado das decisões tomadas até a versão 1.5. Os requisitos aprovados são diretrizes do produto; hipóteses, números e escolhas técnicas preliminares não são promessas comerciais nem garantias de desempenho. Este documento deve ser versionado e atualizado após as decisões seguintes.

## 1. Visão e objetivos

Criar uma plataforma imobiliária independente que reúne busca conversacional, anúncios, inteligência de mercado, avaliações, reputação profissional e ferramentas de gestão. O portal público atrai consumidores; o ambiente profissional gera valor para anunciantes, que podem contribuir voluntariamente com estoque qualificado. A monetização combina benefícios gratuitos e recursos premium.

Mercado inicial: Curitiba, com expansão progressiva à região metropolitana, Paraná e outros mercados conforme validação. A Build pode participar como usuária piloto, com isolamento efetivo dos dados e sem preferência nos resultados. A disponibilidade jurídica da marca Núcleo, domínio e relação com Núcleo 360 ainda requer decisão e verificação.

### Públicos
- Imobiliárias e corretores com CRECI ativo e validado: anunciam e utilizam ferramentas profissionais.
- Compradores e locatários: buscam e comparam imóveis.
- Equipe Núcleo: administração, segurança, suporte e qualidade.
- Proprietários particulares: não anunciam diretamente no lançamento; expansão futura possível.

Escopo inicial: venda e locação de imóveis, inclusive novos. Módulo específico de incorporadoras e lançamentos adiado. Prever categorias residenciais, terrenos, comerciais e rurais no modelo de dados; ativação de cada categoria depende da maturidade dos dados e funcionalidades.

## 2. Decisões aprovadas

| Tema | Decisão |
|---|---|
| Anunciantes | Imobiliárias e corretores com CRECI ativo |
| Modelo comercial | Gratuito com opções premium |
| Escopo | Vendas e locações |
| Atendimento | Direto ou gestão inteligente, à escolha do anunciante |
| Oferta repetida | Imóvel único com todos os anunciantes vinculados |
| Reputação | Avaliações verificadas de empresas e corretores |
| Dados | Inteligência híbrida: próprios, públicos pertinentes e licenciados |
| Ambiente profissional | Modular e integrado a CRMs existentes |
| Publicação | Automatizada após habilitação; supervisão por exceção |
| Lançamento | Modular, controlado e regional |
| Infraestrutura | Híbrida gerenciada |
| IA | Independente de fornecedor; OpenAI como início proposto |
| Identidade | Adaptativa, escuro como assinatura, opção clara |
| Indicações | Créditos e benefícios de IA após ativação qualificada |

## 3. Portal público

Pesquisa por texto, voz, filtros e mapas. Interpretação de preferências e conversão em critérios estruturados: compra/locação, localização, orçamento, quartos, metragem, vagas, características, deslocamento e entorno quando houver dados suficientes. Permitir perguntas de refinamento, manter contexto e retornar somente imóveis reais. Distinguir preferência de requisito obrigatório. Não preencher informações desconhecidas como se fossem fatos.

Página de imóvel com características, mídia, localização apropriada, preço das ofertas, disponibilidade, comparações, anunciantes, reputação e contato. Não revelar endereço preciso ou dados privados sem autorização apropriada. Exibir preço inicial de forma transparente quando houver várias ofertas. Pesquisa livre sem cadastro; cadastro para favoritos persistentes, alertas, contato, visitas e histórico entre dispositivos, sujeito a validação de UX. Otimizar páginas públicas úteis e indexáveis, sem conteúdo repetitivo vazio.

## 4. Imóveis, anúncios e deduplicação

Entidades distintas: imóvel físico e oferta comercial. Um imóvel pode ter diversas ofertas vinculadas, cada qual com anunciante, preço, condições, contatos e status próprios. Nenhuma preferência para quem publicou primeiro nem para parceiro relacionado à Build.

Cadastro manual inteligente, XML autorizado, CSV/Excel e APIs compatíveis. Importações serão assíncronas, por lotes, com idempotência, relatórios de erro, reprocessamento e sincronização de disponibilidade. Não coletar anúncios de terceiros sem autorização. Processar imagens, validar tipos/tamanhos, remover metadados desnecessários e gerar versões adequadas para web.

Deduplicação usa evidências: localização, endereço/unidade quando disponível, área, características, identificadores e similaridade de mídia autorizada. Alta confiança permite agrupamento automático. Incerteza exige revisão; evitar confundir unidades semelhantes do mesmo edifício. Preservar trilha de auditoria e possibilidade de desfazer agrupamentos. Todos os anunciantes legítimos aparecem. Ofertas patrocinadas identificadas não alteram artificialmente reputação ou compatibilidade.

## 5. Atendimento e Núcleo Pro

Modalidades por anunciante: (1) contato direto ao WhatsApp comercial com registro mínimo da origem; (2) qualificação de interesse e gestão inteligente de leads, encaminhada ao anunciante responsável, com distribuição na equipe, acompanhamento e métricas. Alteração posterior sem perder histórico. Não redistribuir dados do consumidor a concorrentes sem solicitação e autorização adequadas.

Módulos profissionais: carteira e qualidade de anúncios; gestão de clientes e preferências; angariações; funil de leads, visitas, propostas e fechamentos; reputação; benefícios; avaliações, comparáveis e inteligência comercial; dashboards acionáveis. CRM modular, interoperável via integrações autorizadas; não obrigar migração.

Match automático entre comprador e estoque autorizado. Antes de publicar uma angariação, sugerir compradores da carteira compatíveis. Quando um comprador ingressa, sugerir imóveis pertinentes. Comparações interempresas não expõem carteiras privadas. Explicações da correspondência e tratamento de informações ausentes.

### 5.1. Integração com portais e site próprio — requisitos obrigatórios (decisão aprovada em 25/12/2026)

**Integração com portais externos.** O Núcleo Pro deve ser a fonte de cadastro e gestão do estoque da imobiliária, permitindo selecionar os anúncios e enviá-los aos portais contratados e autorizados, incluindo Chaves na Mão, Imóvelweb, ZAP, Viva Real e OLX como candidatos prioritários. A lista final e a modalidade (XML, API, webhook ou outro canal oficial) dependem de documentação, homologação e condições comerciais de cada parceiro. Sincronizar alterações de valores, características, mídia, disponibilidade e retirada de anúncios, com status por canal, histórico de envio, reprocessamento e alertas de falhas. Receber leads dos canais compatíveis no CRM/Núcleo Flow com origem, anunciante, consentimento e deduplicação, sem encaminhamento indevido. Planos de outros portais são independentes; não prometer publicação ou integração antes da validação comercial e técnica.

**Site próprio integrado por imobiliária.** Cada imobiliária deve poder ter seu próprio site, com identidade visual, marca, contatos e, quando autorizado e configurado, domínio próprio. O site usa a carteira pública autorizada daquela organização, sincronizada com o Núcleo Pro; alterações e despublicações não exigem recadastro. Oferecer busca, filtros, fichas de imóveis, formulários e contato comercial, responsividade, SEO e encaminhamento de leads ao Núcleo Flow/CRM respeitando o modo de atendimento da organização. Nunca expor dados internos de imóveis, proprietários, clientes ou negociações externas. Isolar organizações inclusive em domínio, cache, mídia, páginas e formulários; verificar titularidade/configuração do domínio antes de ativar. Não vincular a marca da imobiliária obrigatoriamente à identidade visual do portal geral.

Ambos são requisitos essenciais do produto, não opcionais no roadmap. Implementação modular e homologação progressiva, com testes de isolamento, sincronização, retirada de anúncios, recepção de leads e falhas de fornecedores. O lançamento comercial deve ter os dois módulos funcionais no escopo inicial homologado; ampliação de portais e modelos de site ocorre progressivamente. Preços, número de templates e portais efetivamente disponíveis no lançamento ainda não foram definidos.

### 5.2. Experiência de inteligência integrada — padrão de produto
     
Flow é uma capacidade nativa do Núcleo, não um componente técnico a ser configurado pelo usuário. Interfaces públicas e profissionais não devem informar nomes de provedores, chaves, modelos, estados de conexão da IA ou mensagens de infraestrutura. Quando uma ação não puder ser concluída, apresentar uma mensagem objetiva e discreta, sem simular sucesso; manter o diagnóstico técnico e a observabilidade no servidor e na operação interna. Demonstrações de imóveis fictícios continuam claramente identificadas. Não afirmar que uma ação de IA foi realizada quando não houve execução.

## 6. Confiança, reputação e publicação

Verificação de imobiliária (CNPJ, registro CRECI jurídico, representante autorizado, contatos) e corretor (identidade, registro profissional, contatos). Priorizar fontes oficiais disponíveis e automação; não presumir existência de API de consulta. Exceção de validação encaminhada para análise.

Publicação automática após habilitação e verificações operacionais. Suspeitas usuais geram ocorrência administrativa sem bloquear indevidamente o anúncio. Riscos críticos fundamentados, como credencial comprovadamente inválida, exposição de dados pessoais ou fraude com evidência suficiente, justificam bloqueio preventivo. Administradores supervisionam exceções, não aprovam todos os anúncios.

Reputação separada de empresa e corretor. Avaliador deve ter conta e interação verificável; classificar evidência de atendimento, visita, negociação ou transação. Avaliações legítimas negativas permanecem sujeitas a regras de moderação, direito de resposta e recurso. Proibir avaliações compradas, identidade falsa, autoavaliação enganosa e ataques coordenados. Selos só representam verificações efetivas.

Classificação deve considerar média, volume, recência e confiabilidade, com tratamento estatístico de amostras pequenas. Novos profissionais não são considerados ruins por falta de avaliações. Oferecer ordenação transparente por reputação, preço, quantidade de avaliações e outros critérios pertinentes. Publicidade jamais aumenta reputação ou altera ocultamente a relevância.

## 7. Núcleo Intelligence

A IA atua por módulos: Search (busca), Valuation (precificação), Match (compatibilidade), Content (conteúdo), Trust (riscos) e Market (mercado). Camada de integração substituível e independente de fornecedor; OpenAI como primeiro fornecedor proposto. Modelos não possuem acesso indiscriminado ao banco, a segredos ou a funções de administração. Ferramentas específicas e permissões por usuário/organização.

Busca: voz mediante autorização, transcrição, interpretação estruturada, consulta determinística ao banco e recomendação explicável. Utilizar banco e PostGIS para filtros, cálculos e raio. Busca semântica opcional para descrições. A IA explica e não inventa dados.

Avaliação: dados próprios, públicos adequados e licenciados; seleção de comparáveis, tratamento de duplicidades/discrepâncias, ajustes das características, faixa estimada, metodologia, evidências e indicação de limitações. Separar preço anunciado de transação confirmada. Avaliação rápida, comparativo avançado e relatório profissional revisável. Não apresentar estimativa automática como laudo formal certificado.

Inteligência de mercado: preços por área, tendências, oferta, variações de preço, liquidez quando existirem dados apropriados; tempo anunciado não equivale necessariamente a tempo de venda. A IA não inventa comparáveis, imóveis ou fatos. Revisão humana em decisões críticas. Custos, qualidade, latência, erros e consumo monitorados; limites contra abuso.

## 8. Monetização e growth

Anúncios gratuitos para profissionais habilitados desde o primeiro imóvel; benefícios progressivos por estoque qualificado; adicionais pagos opcionais. Proposta comercial a validar: 10/30/75/150 imóveis ativos e qualificados; exemplos de franquia de avaliações 5/15/30/60 mensais. Não são valores definitivos. Qualificação exige cadastro completo, autorização, fotos adequadas, disponibilidade e atualização; duplicidades dentro da carteira não geram vantagens. Definir tolerância para redução legítima de estoque. Não recompensar anúncio falso.

Receitas potenciais: créditos de IA, assinaturas premium, publicidade identificada, inteligência de mercado e integrações financeiras futuras sujeitas aos requisitos aplicáveis. Busca pública gratuita com limites técnicos contra abuso. Programa aprovado de indicações: recompensas em créditos/benefícios de IA somente após ativação real e verificada; critérios, limites, expiração, antifraude e custo ainda a definir. Não prometer dinheiro ou comissão ao indicado no modelo inicial.

Aquisição: piloto com imobiliárias convidadas, importação autorizada de carteira, valor imediato por avaliação, SEO útil, páginas públicas de perfis, compartilhamento e alertas autorizados. Metas ilustrativas de piloto: 10 imobiliárias, 1.000 anúncios e 50 corretores; não garantidas. Expansão regional por densidade e métricas, não apenas publicação de novas cidades.

## 9. Arquitetura técnica proposta

Monólito modular com fronteiras claras; separar serviços quando evidências de escala justificarem. Componentes propostos: Next.js/React/TypeScript, CSS/Tailwind e Motion; PostgreSQL/PostGIS gerenciado via Supabase, Auth; Cloudflare R2 para fotos públicas; Amazon S3 para arquivos privados e backup; Python para modelos de avaliação; Vercel para aplicação; GitHub para código; Playwright/Vitest para testes. Fila e workers para XML, processamento de imagens, sincronizações, análises em lote e notificações. Selecionar fila/worker e configuração concreta durante a fundação técnica.

Dados privados e segredos em serviços autorizados, criptografia em trânsito e repouso, políticas de acesso por organização e função, autenticação forte para administradores, URLs temporárias para recursos privados. RLS e validação de autorização no backend; testar isolamento entre organizações inclusive em APIs, busca, relatórios, exportações, caches, arquivos e ferramentas de IA. Logs de auditoria, limites de requisições, monitoramento, backups e testes de restauração; nunca tratar disponibilidade da nuvem como substituto de backups.

Ambientes DEV, STAGING e PROD isolados, sem dados pessoais reais em testes sem os controles apropriados. Credenciais fora do código, rotação e gestão de segredos. Migrações versionadas, CI/CD, testes de autorização, desempenho e recuperação. Domínio, contas, repositórios e infraestrutura controlados pela empresa. Definir residência de dados, fluxos internacionais, retenção e exclusão; validar obrigações de privacidade/segurança antes da produção. Auditoria independente antes da entrada de dados sensíveis reais.

Entidades iniciais: organizações, usuários, associações e papéis, credenciais profissionais, imóveis, anúncios, mídias, vínculos e agrupamentos, histórico de preços/status, clientes e preferências, leads e interações, avaliações de reputação e evidências, avaliações de mercado e comparáveis, assinaturas, créditos e ledger de consumo, indicações, consentimentos, verificações, ocorrências, logs, importações, integrações e notificações.

## 10. Design e acessibilidade

Identidade adaptativa: escuro como assinatura, opção de tema claro; conceito inicial azul noturno #090D19, superfície #171C2D, violeta #9870E8, grafite #35334F, branco gelo #F5F5F7 e verde de confiança #27805C. Paleta final e logotipo ainda a desenhar e verificar. Referências de qualidade sem copiar interfaces proprietárias: Linear, Apple, Attio e Perplexity.

Portal conversacional com voz, texto e fotos em destaque; painel profissional acionável; design responsivo. Motion autoral, feedback de carregamento e transições, sem impedir velocidade ou navegação. Acessibilidade, contraste, teclado, foco visível, leitores de tela e preferência por movimento reduzido. Sem depender apenas de cor para comunicar status.

## 11. Roadmap e critérios

1. Fundação: arquitetura, repositório, ambientes, autenticação, papéis, migrações, segurança, testes.
2. Portal: design system, busca, páginas de imóvel, fotos, filtros, mapa, responsividade.
3. Núcleo Pro: onboarding e habilitação, cadastro de carteira, XML/CSV, publicação e qualidade; integrações autorizadas com portais externos e site próprio integrado por imobiliária (requisitos obrigatórios).
4. Inteligência: pesquisa por voz/texto, avaliação com dados autorizados, conteúdo, deduplicação.
5. Relacionamento: perfis, reputação, atendimento direto/inteligente, match.
6. Monetização: benefícios, créditos, limites, planos e indicação.
7. Administração: ocorrências, moderação, monitoramento, auditoria, recuperação e testes finais.
8. Piloto e lançamento controlado: imobiliárias reais autorizadas, validação, suporte, desempenho e ajustes.

Segurança e observabilidade começam na fase 1. Cada módulo precisa de implementação funcional, testes automatizados, autorização, UX móvel, desempenho, documentação e revisão. Nenhum módulo com risco crítico aberto será aprovado para produção.

Indicadores: aquisição e ativação de anunciantes, estoque único/qualidade, pesquisas, contatos, volume e confiabilidade de avaliações, conversão, retenção, uso de IA, custo por operação, assinaturas, erros de agrupamento, incidentes e desempenho.

## 12. Próxima decisão — protocolo de entrada em produção

Proposta: critérios mensuráveis de lançamento por fase, com testes automáticos e piloto privado antes de abrir ao público. A aprovação humana deve se concentrar em decisões de lançamento e ocorrências excepcionais; não em cada anúncio validado.

Antes de iniciar programação em produção: consolidar PRD, modelo lógico de dados, fluxos de autorização, contratos de API, requisitos não funcionais, plano de testes, custo por operação, plano de incidentes, integração de dados e design system. Confirmar domínio/identidade jurídica, titularidade das contas, responsáveis operacionais, fornecedores de dados e condições do piloto. Criar backlog priorizado e critérios de aceite por módulo.

## 13. Registro de alterações

v0.1: anunciantes profissionais; v0.2: freemium; v0.3: venda e locação; v0.4: duas modalidades de atendimento; v0.5: agrupamento e reputação; v0.6–0.7: avaliação e dados híbridos; v0.8–0.9: CRM modular, verificação e publicação automatizada; v1.0: lançamento controlado; v1.1: infraestrutura; v1.2: IA independente; v1.3: identidade adaptativa; v1.4–1.5: crescimento e indicação por créditos/benefícios. Nenhum código ou ambiente de produção foi criado nesta consolidação.

### Busca e decisão do comprador
O portal e os sites das imobiliárias terão busca por texto e voz, seleção de favoritos e comparação de imóveis. O motor consulta apenas ofertas públicas elegíveis e respeita o escopo de cada site. A análise apresenta compatibilidade com as preferências declaradas, evidências e dados ausentes, sem priorizar um anunciante pela classificação. Etapa inicial: critérios estruturados e favoritos locais; evolução: Flow semântico e sincronização com conta.

### Limites da inteligência pública e profissional
Busca pública por IP verificado na infraestrutura, identificador HMAC (sem IP bruto no ledger), 15 tentativas em 24 horas, 6 por hora e teto mensal global ajustável pelo fundador. Usuários em rede compartilhada podem dividir a cota; intenção de oferecer franquia por conta cadastrada posteriormente. Filtros, favoritos, paginação e consulta de imóveis não consomem IA. Imobiliárias têm franquia profissional por organização, inicialmente 100 operações concluídas ao mês, ajustável no Control, independentemente do número de corretores; buscas de compradores não consomem franquia profissional. Proposta de módulo futuro: 20 gerações de descrição ao mês com até três versões por geração, revisão humana e sem publicação automática. Custos monitorados de forma separada por finalidade.

### Tese comercial para a apresentação de lançamento
**Um CRM completo, um portal imobiliário de referência e a inteligência que conecta os dois.** A ambição do Núcleo é tornar-se o melhor portal imobiliário de Curitiba para compradores e imobiliárias, com experiência de busca superior, carteira integrada, relacionamento com clientes e inteligência operacional no mesmo ecossistema. A redução da dependência de múltiplos portais pagos é um objetivo comercial: a imobiliária cadastra e gere sua carteira uma vez, publica no Núcleo e pode manter canais externos durante a transição, sem obrigatoriedade de abandonar seus contratos. A proposta deve enfatizar economia potencial de tempo e investimento, qualidade e rastreabilidade da publicação, leads qualificados, busca inteligente, sites próprios e gestão em uma plataforma. Não prometer liderança, volume de leads, posição em portais ou redução de despesa antes de medir resultados do piloto. Demonstrar, com dados reais autorizados, integração, atualização/retirada de oferta, conversão, custo por lead e experiência de uso.

### Flow — descrição do anúncio (035)
Franquia de 20 gerações por mês por imobiliária, compartilhada pelos profissionais autorizados, com três sugestões por geração. Único indicador no Núcleo Pro: contador junto ao botão Gerar descrição, na seção de descrição do imóvel. A escolha preenche o texto editável, sem salvar ou publicar automaticamente. Consumo separado contabilmente, monitorado no Control, e sem exposição de dados privados ao provedor.

### Pilar comercial — geração de oportunidades de angariação pelo portal
A avaliação gratuita com atendimento é uma porta de entrada para proprietários que desejam conhecer o valor de mercado de seus imóveis. A proposta comercial é gerar demanda nos dois lados: compradores e proprietários com potencial intenção de venda ou locação. O Núcleo captura a solicitação voluntária, com conta confirmada e aceite explícito do atendimento antes do resultado, e centraliza oportunidades autorizadas no Control. A operação poderá atender diretamente ou encaminhar a parceiros do Núcleo Pro mediante autorização específica e fluxo auditado; não há livre comercialização de dados pessoais. Este é um dos principais pontos da apresentação do projeto, juntamente com CRM + portal + sites próprios, redução da dependência externa e transparência das integrações. Validar conversão, qualidade das oportunidades e consentimento em piloto antes de prometer volume de angariações.

### Decisão de escopo — 25/12/2026
Portal público: a solicitação de avaliação gera confirmação de recebimento ("Em breve enviaremos a avaliação"), sem disponibilizar cálculo imediato. A análise comparativa permanece interna no Control; a ferramenta profissional do CRM mantém o relatório. O envio posterior será realizado pela operação do Núcleo; não há promessa de envio automático. Contato no CRM: somente botão manual de WhatsApp com telefone disponível e autorizado, sem chatbot ou mensagem automática. Próximo módulo: reputação baseada em contas e interações comprovadas, com moderação; compatibilização inteligente entre compradores e imóveis e homologação dos portais externos ficam para depois. Padrão de campos monetários: pt-BR com agrupamento de milhares durante a digitação e centavos explícitos nos valores financeiros; metragem, quantidades, CEP, telefone, códigos e anos não recebem agrupamento automático.

Control: arquivamento e restauração de avaliações pelo fundador com MFA, auditados e sem eliminar registros ou fotografias. Solicitações revogadas não podem ser reabertas nem aparecer na fila de arquivados.

### Reputação — módulo 043
- Agência: uma avaliação por conta confirmada por organização, vinculada exclusivamente a interesse enviado pelo portal. Elegível após registro de atendimento ou após 24h sem resposta. Profissional: uma avaliação por conta por vínculo profissional, somente com primeiro atendimento registrado pelo próprio profissional no CRM. Vínculos atuais e anteriores com a organização impedem autoavaliação.
- Nota de 1 a 5, comentário opcional. Publicação condicionada à revisão do Control, sem interferência comercial. Autor público identificado genericamente como cliente do Núcleo; não publicar nome, contato, ID de lead ou endereço. Limites básicos e moderação não substituem operação antifraude.
- Ordenação das ofertas pelo índice ajustado (prior de cinco avaliações com nota 3,5), contagem como desempate, seguida de preço e nome; ofertas sem avaliações depois das avaliadas, sem nota artificial. Nota média real e número de opiniões são públicos; amostra inferior a cinco é sinalizada. Usuário pode ordenar por menor preço ou por nome. Anúncios premium não interferem na reputação.
- Direito de resposta: proprietário/administrador responde pela empresa; profissional avaliado responde pela própria avaliação. Resposta também moderada. Denúncias não removem automaticamente comentários; decisões fundamentadas, reversíveis e auditadas pelo fundador autenticado em dois fatores. Autor pode retirar sua avaliação; retirada não é reversível pelo Control.
- Perfis públicos: organização com credencial vigente, profissionais vinculados com avaliações publicadas. A nota do profissional é separada da imobiliária. Não implicar certificação individual de CRECI por vínculo com empresa.
- Control: uma aba Reputação, filtros de pendentes, denúncias, publicadas, ocultadas/retiradas e todas; busca paginada, detalhe expansível e decisão com fundamento. Sem acesso às informações de contato neste módulo. Sem copiar avaliações de outros portais.

## SEO — requisito permanente de crescimento

A arquitetura do portal deve permitir descoberta orgânica por finalidade, região, tipo e imóvel real, com URLs canônicas, sitemap e medição via Search Console. Curitiba é a primeira cidade; Top 3 é objetivo comercial, não promessa. A indexação depende de homologação do domínio de produção. Ver [política técnica de SEO](../architecture/seo.md).
