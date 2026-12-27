# Núcleo — SEO e aquisição orgânica (prioridade de lançamento)

## Base implementada
- Páginas públicas SSR de Curitiba/PR, compra e locação ( `/comprar/curitiba`, `/alugar/curitiba`), com combinações de bairro real e categoria, como `/comprar/curitiba/agua-verde/apartamentos`. Resultados vêm do catálogo anônimo de imóveis elegíveis. Rotas vazias ou inválidas não são indexáveis; não gerar conteúdo fictício.
- Páginas de entrada para avaliação (`/avaliacao-de-imovel/curitiba`) separadas do formulário e histórico pessoal (`/avaliar`, noindex). SEO não depende do login de usuários.
- Metadata dinâmica para ficha pública; canônica agrupa as ofertas de um mesmo imóvel por finalidade. Links de oferta continuam funcionais mas não são páginas indexáveis independentes. Open Graph e JSON-LD RealEstateListing (não garante rich result).
- `/explorar` indexável somente sem filtros (primeira página); parâmetros arbitrários, busca natural, combinações e tokens não indexáveis. Páginas regionais têm paginação por links reais.
- `/robots.txt`, sitemap index `/sitemap.xml` e lotes `/sitemaps/0.xml`, etc.; consulta exclusivamente RPC pública com paginação, sem credenciais privilegiadas. Até 1.000 imóveis por lote, 10.000 lotes; sem falsos lastmodified. Falha de catálogo devolve 503. Cache compartilhado de 5 minutos para sitemap, sem cache de informações privadas.
- Noindex padrão do layout. Painel, conta, autenticação, demonstrações e Control também protegidos por política de cabeçalhos. Robots não é segurança: autenticação, RLS e RPCs públicas permanecem obrigatórias.

## Gate de produção (não ativar em homologação)
1. Domínio HTTPS definitivo, DNS/TLS, ambiente e conteúdo profissional verificado.
2. `NUCLEO_PUBLIC_ORIGIN=https://<domínio>`, `NUCLEO_PUBLIC_INDEXING=true`, NODE_ENV=production somente no portal real. Sem origem HTTPS configurada o SEO do portal permanece fechado. Nunca liberar o ambiente local.
3. Verificar gestão no Google Search Console; enviar sitemap; inspecionar HTML, canônicas, resultados vazios, remoções e indexação real. Monitorar impressões, cliques, CTR, conversão de leads e Core Web Vitals (mobile/desktop).
4. Medir qualidade do inventário, duplicidades, anúncios removidos, páginas de bairro úteis e cobertura de consultas. Não confundir tráfego pago com ranking orgânico.
5. Sites próprios permanecem noindex até homologar sua estratégia SEO com domínio verificado, canônicas próprias, sitemap por organização e links naturais. Não misturar com sitemap principal.
6. Escala: a RPC atual de regiões é limitada a 200 entradas; o catálogo usa offset e contagem, com correspondência textual de localização. Antes da expansão nacional, criar índice regional por ID oficial, RPC exata, paginação estável/keyset, snapshot de sitemap em job e cache com invalidação por publicação/moderação. Monitorar custo das consultas e consistência dos lotes sob alterações simultâneas.
7. Priorizar pesquisas de bairro e categoria verificadas, datas de atualização reais, relatórios de mercado agregados a partir de dados suficientes; sem páginas artificiais, backlinks manipulativos ou promessas de ranking.

SEO é um trabalho contínuo de produto, tecnologia e aquisição. Top 3 Curitiba é meta estratégica, não garantia nem tração observada.
