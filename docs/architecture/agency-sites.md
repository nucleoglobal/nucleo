# Núcleo Sites — arquitetura inicial

- Um único aplicativo Next.js serve sites independentes de várias imobiliárias. Não se cria um servidor, banco ou instalação de código por cliente. Cada configuração é associada à organização; a rota pública inicial é `/s/{slug}`.
- O primeiro endereço publicado fica reservado à organização mesmo após retirada do ar. Rascunho e versão publicada são independentes e a versão é controlada por revisão otimista.
- Proprietários e gestores com permissão explícita de integração podem administrar o site. Publicação exige uma organização ativa e verificada.
- A carteira é consultada em tempo real nas ofertas públicas elegíveis daquela organização. Não se replica cadastro, contato de proprietário ou caminho privado de mídia. O formulário de atendimento existente recebe a oferta específica do anunciante.
- Flow gera propostas de configuração estruturadas, revisadas pelo gestor antes de serem salvas; não executa código nem publica. O reconhecimento por voz depende do navegador.
- Próximos passos antes da produção: homologação SQL e ponta a ponta, homologação do domínio personalizado, provisionamento de DNS/TLS e revalidação periódica de propriedade, estratégia de cache/invalidação e SEO, identidade visual ampliada e origem específica de leads do site. O fluxo de atendimento inicial usa a página do anúncio no Núcleo, com a oferta da própria imobiliária.

## Domínio personalizado

- Um domínio por imobiliária na primeira versão. O titular registra o domínio no registrador de sua escolha. O Núcleo não compra nem solicita credenciais do registrador.
- Após informar o hostname exato (por exemplo, `www.squadra.com.br`), a imobiliária insere o TXT exclusivo em `_nucleo-verification.<hostname>`. Um pedido pendente não reserva o domínio nem permite roteamento. Apenas a confirmação exata pelo resolvedor DNS do servidor permite a vinculação exclusiva. Não há RPC para o navegador declarar a prova concluída.
- O domínio verificado resolve somente para o site público ativo; desligamento do site ou perda de habilitação interrompe essa resolução. Um conflito de domínio já vinculado exige revisão de titularidade pelo suporte. O titular pode desconectar o domínio.
- Configuração do ambiente (somente servidor): `SUPABASE_DOMAIN_SERVICE_ROLE_KEY` (credencial de servidor para confirmar a prova, nunca no cliente), `NUCLEO_SITE_CNAME_TARGET` (destino fornecido pelo provedor da infraestrutura), `NUCLEO_PLATFORM_HOSTS` (lista de hosts autorizados da plataforma, primeiro é a origem HTTPS do portal), e `NUCLEO_CUSTOM_DOMAINS_ENABLED=true` somente depois de provisionar ingresso/TLS e validar roteamento. Por padrão o roteamento externo está desligado. Os hosts personalizados não têm acesso a páginas administrativas.
- A raiz e www são hostnames distintos; nesta versão só o hostname escolhido é roteado. O redirecionamento raiz/www e certificados adicionais dependem do ingress. Antes de produção, homologar domínio externo, certificado, revalidação/transferência de titularidade, revogação, isolamento e proteção contra abuso.

## Capa independente

Capa por imobiliária, carregada como arquivo JPEG/PNG/WebP de até 5 MB, recomendação 1920 × 1080 (16:9). O servidor decodifica e reprocessa para WebP, ajustando a resolução e removendo metadados. O arquivo fica em bucket privado, separado do catálogo. O rascunho aponta para nova imagem sem alterar a versão pública até a publicação; restauração permite usar a foto automática da carteira. O endpoint confere a referência pública e o estado da imobiliária ou a autorização da prévia a cada acesso. Rotina de coleta de arquivos antigos sem referências deverá ser incluída na operação antes da produção.

## Logo e galeria de capas

A aba Imagens tem duas áreas: logo institucional do site (opcional, independente do perfil profissional) e capa. A logo possui bucket privado próprio, revisão de rascunho/publicação e RPCs de acesso equivalentes à capa. A imagem é reprocessada como WebP, preservando a proporção e transparência; não é cortada em quadrado. A publicação troca as referências em conjunto. Sem logo, a marca textual permanece. Tanto na plataforma quanto no domínio próprio, cabeçalho e rodapé exibem a logo publicada.

A galeria é formada por dez imagens originais de arquitetura ilustrativa, geradas com o recurso integrado de imagem e otimizadas em WebP (pasta apps/web/public/site-covers). Os identificadores são fixos; o servidor aceita apenas o ID da galeria e lê o arquivo local conhecido, nunca uma URL ou caminho fornecido pelo usuário. A seleção usa o fluxo seguro de armazenamento da capa já existente. Os temas são casa contemporânea, horizonte urbano, interiores sofisticados, arquitetura minimalista, bairro arborizado, residência de alto padrão, casa e jardim, vista panorâmica, entrada residencial e lar contemporâneo. As imagens não representam imóveis reais à venda.
