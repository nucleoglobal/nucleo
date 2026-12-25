# NÚCLEO — Design System
**Versão 1.0 | 25/12/2026 | Estado:** especificação visual e de experiência para revisão.  
**Base:** Documento Mestre v1.5, Arquitetura Técnica v1.0, Modelagem Lógica v1.0 e Matriz de Permissões v1.0.  
**Direção aprovada:** identidade adaptativa com assinatura escura, tecnologia sofisticada, movimento autoral e tema claro opcional. Não representa logotipo final nem interfaces implementadas.

## 1. Identidade e princípios

- Posicionamento: O mercado imobiliário, conectado pela inteligência.
- Personalidade: precisa, humana, confiável e ambiciosa; premium sem ostentação.
- O centro da interface pública é a pesquisa, não publicidade. Imóveis reais, evidências, transparência e ações claras têm prioridade.
- No Pro/Admin, priorizar informação acionável, densidade equilibrada, consistência e prevenção de erros. Não adicionar cartões, numerações e textos apenas decorativos.
- Não reproduzir layouts proprietários de portais, CRMs ou aplicações de referência. Construir linguagem própria, com elementos derivados da ideia de conexão, órbita e nós, sem clichês de IA.
- Usar fotos reais autorizadas dos imóveis, preservando proporção e sem alterar características de maneira enganosa. Mídia ilustrativa deve ser identificada quando não representar um imóvel real.
- Usar logos de parceiros somente com autorização. Nome, domínio, marca e logotipo seguem pendentes de definição jurídica e design final.

## 2. Tokens de design

Tokens semânticos devem ser consumidos por componentes; evitar hexadecimal espalhado. Cores iniciais sujeitas a teste de contraste em cada contexto real. Nenhuma cor é garantia automática de WCAG.

| Token semântico | Escuro | Claro | Uso |
|---|---|---|---|
| background | #090D19 | #F5F5F7 | Fundo principal |
| surface | #171C2D | #FFFFFF | Painel/cartão |
| surface-raised | #22273A | #ECECF0 | Camada elevada/sobreposição |
| border | #35334F | #D9D9E3 | Divisórias e bordas |
| text-primary | #F5F5F7 | #191C2A | Texto principal |
| text-secondary | #B9B5CB | #57566A | Texto secundário |
| accent | #9870E8 | #6744BC | Violeta de marca/ação |
| on-accent | #090D19 | #FFFFFF | Texto sobre ação principal* |
| success | #6AC9A0 | #216548 | Estado positivo |
| warning | #F3C36E | #8A5610 | Revisão/atenção |
| danger | #FA8D93 | #A52C3D | Risco/erro |
| info | #82B7F5 | #245D9D | Informação |
| focus-ring | #C1A8FF | #6744BC | Foco visível |

* Validar contraste real da combinação texto/fundo; ajustar tonalidade ou peso se necessário. Estados não são comunicados somente por cor: ícone, texto, etiqueta ou padrão acessível.

**Tipografia:** proposta de família principal Manrope (ou fonte equivalente licenciada e otimizada) e fonte de números tabulares compatível. Confirmar licença, acentos PT-BR, desempenho e legibilidade. Fallbacks system-ui, sans-serif. Números monetários e indicadores com alinhamento tabular.

| Estilo | Desktop | Celular | Uso |
|---|---:|---:|---|
| Display | 44–56 px | 32–40 px | Hero público, sem quebrar em excesso |
| H1 | 32–40 px | 26–32 px | Título de página |
| H2 | 24–28 px | 22–24 px | Seção |
| H3 | 18–20 px | 17–19 px | Grupo relevante |
| Body | 15–16 px | 15–16 px | Texto e formulários |
| Small | 13–14 px | 13–14 px | Apoio e metadados |
| Caption | 12–13 px | 12–13 px | Fonte, precisão, estado; nunca informação essencial minúscula |

Escala de espaçamento: 4, 8, 12, 16, 20, 24, 32, 40, 48, 64, 80 px; grid responsivo 4/8/12 colunas; gap padrão 16/24 px. Raios 6 px para controle pequeno, 10–12 px para campos, 16 px para cartões, 24 px para contêineres especiais. Pill apenas para filtros/etiquetas adequados. Sombras sutis; contraste de camadas em dark, sem glow indiscriminado.

Ícones: conjunto consistente de traço e tamanhos 16/20/24/32 px, proposta Lucide. Animações e ícones autorais pontuais para voz, busca, marca e inteligência. Ícone isolado com nome acessível e tooltip quando necessário. Nunca criar ilustrações falsas de imóvel.

## 3. Layout e navegação por público

### Portal público
- Cabeçalho discreto: marca, Comprar/Alugar, navegação relevante, conta; sem exigir login para busca.
- Hero inicial: um campo protagonista de texto/voz, exemplos curtos clicáveis e alternativa de filtros; fotografia ou detalhe visual discreto; busca funcional acima da dobra.
- Resultados: barra de busca persistente, chips de critérios editáveis, filtros avançados, número de resultados, ordenação e alternância lista/mapa; agrupamento por imóvel, não um cartão duplicado por anunciante.
- Desktop: lista e mapa lado a lado quando útil; mobile: abas lista/mapa e filtros em bottom sheet. Evitar mapas que bloqueiam scroll.
- Detalhe: galeria com fotos autorizadas, preço/condições, informações, localização permitida, evidência de disponibilidade, anunciantes com reputação verificada, comparação e ação de contato.
- Perfil profissional/empresa: identidade, registros verificados, avaliações, anúncios e contato legítimo; não expor dados privados.
- Conta: favoritos, pesquisas/alertas, contatos e visitas, privacidade e preferências.

### Núcleo Pro
- Sidebar de navegação modular, recolhível em telas pequenas. Header com organização atual, busca, notificações e conta. Mudança de organização explícita.
- Início: indicadores acionáveis, tarefas, fila comercial e sugestões de IA fundamentadas; filtros por período e escopo. Gráfico somente quando ele melhora decisão.
- Imóveis: tabela densa/responsiva, filtros, estado, qualidade, origem, edição por ação, convite à integração, histórico. Não confundir imóvel canônico com anúncio próprio.
- Leads/CRM: lista, funil quando pertinente, detalhe lateral ou página com timeline e próximas ações; modo direto e inteligente nas configurações.
- Avaliação: formulário contextual, comparáveis, faixa de estimativa, metodologia/fonte, limitações e CTA de relatório. Sem preço genérico inventado ou laudo certificado automaticamente.
- Equipe: membros, papéis personalizáveis, permissões granulares (próprios/atribuídos/equipe/organização), políticas diretas/aprovação/negada e fila com comparação antes/depois.
- Benefícios/créditos: saldo, nível, critérios de qualificação, consumo, indicação e plano. Custos e mudanças de cobrança devem ser claros; sem CTA enganoso.

### Núcleo Admin
- Navegação claramente identificada como administração; não reutilizar tela Pro como se fosse mesma permissão.
- Painel operacional com filas, severidade, estado, atribuição, filtros, evidências privadas e decisão auditável. Não listar informações sensíveis desnecessárias.
- Verificações profissionais e ocorrências comuns em exceção, contenção de risco crítico, moderação de reviews e contestação. Motivo obrigatório em ações sensíveis.
- Indicadores de saúde, importações, IA, faturamento autorizado, auditoria e acesso de suporte limitado.

## 4. Componentes reutilizáveis e estados

| Componente | Variações / requisitos |
|---|---|
| Button | primary, secondary, tertiary, destructive; normal/hover/focus/disabled/loading; não permitir duplo envio |
| Field | texto, número monetário, área, CEP, data, autocomplete; label persistente, erro local, dica necessária, validação servidor |
| SearchComposer | texto, voz, critérios, sugestões editáveis, envio, cancelamento e alternativa manual |
| PropertyCard | imóvel único, foto, preço inicial/condições, características, localização pública, número de anunciantes, compatibilidade explicável |
| ListingOfferCard | anunciante, CRECI verificado, reputação/volume, preço, forma de contato, disponibilidade; destaque patrocinado identificado |
| Rating | nota, quantidade de avaliações, elegibilidade, fonte da verificação; sem amostra consolidada quando apropriado |
| PhotoGallery | capa, thumbnails, tela ampliada, alt text significativo, keyboard, lazy load, formatos otimizados |
| MapView | pontos/cluster, seleção sincronizada, área de pesquisa, geometria pública autorizada, fallback lista |
| DataTable | cabeçalho, paginação, filtros, ordenação, seleção, estados vazios, ações contextualizadas; virtualização se necessária |
| StatusBadge | publicado, rascunho, pendente, revisão, suspenso, vendido/locado; texto + ícone; não usar badge como decoração |
| Dialog/Sheet | foco preso enquanto aberto, Esc, retorno de foco, confirmação destrutiva e proteção de edição não salva |
| ApprovalDiff | antes/depois, preço vigente vs solicitado, motivo, origem, versão, aprovador; sem aceitar proposta obsoleta |
| CreditMeter | saldo/limite, próximo nível, consumo explícito, política, feedback após cobrança |
| AIInsight | recomendação, fonte/dados utilizados, incerteza, explicar/ignorar, nunca aparentar ação concluída sem confirmação |
| Toast/Alert | feedback conciso e acessível, sucesso após resposta real; erro persistente quando requer ação |
| Skeleton/Empty/Error | espaço estável, vazio útil, retry idempotente, fallback quando IA indisponível |
| VerificationBadge | critérios efetivamente comprovados, descrição/tooltip; não vender selo |

Todos os componentes devem ter exemplos em ambos os temas, keyboard, foco, hover, estado ativo, disabled, loading, erro, sucesso e tamanhos relevantes. Usar componentes semânticos nativos quando possível. Preferir filtros em chips removíveis quando critérios já selecionados; não usar controles decorativos. Testar títulos longos e números monetários.

## 5. Movimento e interação

Movimento é linguagem de interface, não obstáculo. Proposta: microinterações 100–180 ms, transições 180–280 ms, entradas de painel 240–360 ms; hero artístico limitado e desligável. Easing suave e consistente. Usar transform/opacity sempre que possível, evitar animações caras de layout; dimensionar para dispositivos modestos. Respeitar preferência de movimento reduzido (substituir por transição simples ou nenhuma); evitar scroll hijacking, loops distrativos, flashes e autoplay de áudio.

- Busca: campo ganha foco e chips novos aparecem sem interromper leitura; resultados mantêm contexto e não saltam de forma desnecessária.
- Voz: estados idle, requesting permission, listening, processing, transcript editable, error, canceled. Nunca mostrar gravação sem permissão ativa, nunca enviar sem feedback claro. Permitir digitação alternativa.
- Cards: leve resposta ao hover/foco, sem ocultar informação em touch.
- Mapa: zoom/pan ao selecionar, com opção de cancelar/retornar à área.
- Navegação: preservar posição/foco em back, URL compartilha critérios públicos, histórico de busca privado fica restrito.
- Dados: atualização perceptível e discreta, não animar tudo a cada render. Loading com cancel/retry onde possível.
- Alertas: sucesso somente quando back-end confirmou; erros não apagam trabalho do usuário.

## 6. Responsividade e acessibilidade

Proposta de breakpoints: 0–599 mobile; 600–959 tablet; 960–1279 desktop; >=1280 widescreen. Validar 360, 390, 768, 1024, 1440 px e zoom 200%. Sem overflow horizontal inadvertido; tabelas podem ter scroll explícito quando necessário. Navegação e botões alcançáveis; targets confortáveis de 44 px quando possível. Design system deve atender WCAG 2.2 AA como meta de aceitação (requer testes, não certificado).

Semântica de headings, labels, links/botões apropriados, foco visível, navegação integral pelo teclado, leitores de tela, validação por aria-describedby conforme implementação, live regions para resultados/erros relevantes, contraste de texto e controles, alternativa a imagens e gráficos, legendas e transcrição quando pertinentes. Comparar temas claro/escuro em condições reais. Acessibilidade também contempla voz desativada e internet lenta.

## 7. Páginas e estados que devem ser prototipados

1. Início pública e pesquisa conversacional (texto/voz; sem resultados; fallback).
2. Lista/mapa com filtros, agrupamento e anunciante.
3. Detalhe de imóvel, comparador e contato direto/inteligente.
4. Perfil profissional, reputação e fluxo de avaliação verificada.
5. Cadastro, login, recuperação e onboarding/habilitação de anunciante.
6. Pro home, carteira, cadastro/edição, importação e status.
7. Lead inbox/funil, detalhe, match e preferências.
8. Avaliação, comparáveis, relatório e fonte/limitações.
9. Equipe/permissões, políticas e fila de aprovações.
10. Benefícios/créditos/indicação e planos.
11. Admin ocorrências, moderação, verificações e trilha.
12. Conta/privacidade/alertas, erros 403/404/500, offline e estados vazios.

## 8. Implementação e governança visual

Componentes TypeScript/React no pacote UI, tokens CSS semânticos com Tailwind, Motion com preferência de acessibilidade, catálogo de componentes proposto via Storybook ou rota privada de desenvolvimento. Código de aplicação não presume acesso porque componente está visível; backend garante permissão. Design system versionado e revisado, com visual regression e testes e2e em resoluções diferentes; evitar duplicar componentes por módulo.

Critérios de aceite: botões funcionam, estado reflete servidor, telas testadas com títulos longos/dados grandes/ausentes, sem clipping, sem deslocamentos graves, contraste e foco auditados, imagens carregadas sob demanda, layout mobile operável, modos escuro e claro consistentes, motion reduzido respeitado, mapa com alternativa, navegação por voz opcional. Metas de desempenho a testar segundo arquitetura técnica; não declarar conformidade sem verificação.

## 9. Pendências antes de produção

Logotipo final, verificação de marca e domínio, tipografia e licenças definitivas, auditoria de contraste, microtexto final, protótipos de telas, escolha do provedor de mapas/geocodificação e suas licenças, revisão visual e usabilidade em imobiliárias piloto. Paleta, escalas, timings e layouts acima são decisões propostas para implementação, não identidade certificada nem telas entregues.
