# Núcleo — preparação operacional de produção

## Artefatos e barreiras de publicação

- Executar `npm run check` (testes, TypeScript, build Web e Control).
- Executar `npm run db:test` em uma base descartável e somente depois `npx supabase migration up` no ambiente local. Não aplicar migração reprovada.
- Criar ambiente de homologação separado, com dados fictícios, e repetir a validação SQL antes da produção. Não usar reset de banco de produção.
- Hospedar Web e Control separadamente. O Control não deve ser uma rota do site público; restringir acesso administrativo e manter MFA obrigatória.
- Configurar a origem pública HTTPS em `NUCLEO_PUBLIC_ORIGIN`, a mesma origem no serviço de autenticação e a URL de callback exata. Configurar um segredo exclusivo com 32 bytes aleatórios em `NUCLEO_RECOVERY_SECRET` em todas as instâncias Web. Não usar valores públicos ou armazenar segredos no Git.
- Configurar SMTP transacional com remetente autenticado e testar confirmação, recuperação e expiração de links.
- Deixar `NUCLEO_PUBLIC_INDEXING=false` até o lançamento. Habilitar indexação somente no build do domínio público real.
- Segredos de banco, IA e processamento de mídia permanecem no servidor. Não expor chaves de serviço em variáveis NEXT_PUBLIC.
- Configurar limites de requisição no ingresso confiável, TLS, monitoramento de erros sem dados pessoais, alarmes de disponibilidade e de custos, rotação de chaves, backups e restauração testada. Validar acesso a domínios próprios e certificados.
- Repetir testes ponta a ponta com consumidor, corretor, gerente, administrador, diretor e fundador; incluir tentativa de acesso cruzado entre imobiliárias, criação de anúncios, fotos, CRM, consentimento, entrega de avaliação e recuperação de senha.

## Entrega de avaliações

O pedido público é recebido sem divulgar estimativa prévia. O fundador autenticado com MFA pode enviar o relatório revisado, a partir de comparáveis suficientes ou faixa manual justificada. O consumidor visualiza o relatório em sua conta. A entrega é registrada e não pode ser sobrescrita pela RPC. Ainda não há e-mail automático de entrega.

## Pendências de produção, sem simulação de serviço

- Homologar portais externos após acesso a contratos e especificações oficiais.
- Provisionar infraestrutura real, SMTP, DNS, processamento de mídia e notificações externas. A central interna não implica push com o navegador fechado.
- Validar privacidade e retenção dos dados pessoais, termos e base legal com responsável apropriado.
- Não classificar a aplicação como pronta para lançamento somente por compilar ou passar testes estáticos.

## Homologação visual e dispositivos (regressão obrigatória)

Checkpoint local de 26/12/2026 — página Explorar e mapa:
- Safari macOS e Chrome desktop: mapa real de Curitiba renderizado; controles em português. Safari confirmou os estilos atualizados após recarregar da origem (Option + Command + R). Uma recarga comum conservou CSS de desenvolvimento antigo; em homologação use build de produção com assets versionados, testando também recarga normal de uma versão anterior.
- Viewports Chromium de 360×800, 390×844 e 768×1024: sem rolagem horizontal; filtros de região e categoria com largura inteira nos telefones; aviso de localização fora do mapa sem encobrir créditos. Zoom e retorno à lista verificados.
- Dispositivos físicos iPhone/iPad (Safari), Android (Chrome) e gestos reais ainda precisam ser testados no ambiente de homologação HTTPS. Testar orientação vertical/horizontal, zoom por toque, teclado, leitura, conexão lenta, tema claro/escuro e reabertura de páginas.
- Ainda não havia anúncio com coordenada aproximada no catálogo observado. Validar pinos, agrupamento, clique, filtros e múltiplas ofertas com uma base descartável de imóveis identificados como dados de teste, não com anúncios fictícios no portal.
- Não aprovar uma release somente porque o ambiente de desenvolvimento compilou; manter checklist visual em cada módulo alterado.
