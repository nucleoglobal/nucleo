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
Com Docker Desktop em execução, na raiz (somente validação):

```sh
npm run db:test
```

Para aplicar migrações locais com uma trava de segurança, use `npm run db:apply`. Esse comando primeiro executa toda a suíte em um banco descartável e só aplica migrações locais se todos os testes passarem. O runner informa o arquivo exato em caso de falha e retorna código de erro. A CI também executa a suíte SQL.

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

### Painel profissional
Acesse /painel após cadastrar e confirmar uma conta profissional. A migração 005
expõe somente operações controladas: organizações próprias, rascunhos, alteração
de preço, aprovação pelo proprietário, cargos e permissões de membros existentes.
O painel consulta até 50 rascunhos/solicitações recentes e até 100 membros;
os filtros locais se limitam aos itens carregados. Publicação, convites,
validação CRECI, cadastro completo de endereço/fotos e CRM ainda não foram liberados.

### Convites e cadastro complementar
Proprietários de imobiliárias podem convidar por e-mail no painel (7 dias de
validade). O destinatário confirma o e-mail, conclui o perfil e aceita em
/conta. O envio automático por e-mail ainda não está implementado; comunique
ao destinatário que deve acessar a plataforma com o e-mail convidado.
A ficha privada do imóvel é acessível pelo título no painel. Dados de endereço,
descrição, características e custos são separados do preço, com revisões
independentes. Até 25 fotos privadas por imóvel, 5 MiB cada, em bucket exclusivo
com políticas de acesso por rascunho. Não use documentos ou fotos reais de
clientes neste ambiente. Verificação de imagem completa, remoção de EXIF,
antimalware, publicação e associação ao imóvel canônico são etapas futuras.
A suíte descartável simula apenas tabelas e políticas do Storage, não o serviço
de transferência de arquivos; a integração real precisa ser validada localmente.

### Verificação e liberação (ainda sem catálogo público real)
O proprietário solicita conferência de CRECI (e CNPJ se imobiliária).
Nenhuma entrada de dados é verificação. Um revisor da plataforma, provisionado
fora do fluxo de cadastro pelo operador autorizado do banco, registra decisão
e referência da fonte consultada em /admin; revisão da própria organização é
proibida. Não existe integração oficial de consulta nesta etapa. A estrutura
aceita CNPJ numérico e alfanumérico (formato Receita Federal: 12 caracteres
alfanuméricos e dois dígitos finais).
A liberação considera credencial verificada, ficha preenchida, escopo de
publicação e aprovação interna quando configurada. A liberação é **prontidão**
para publicação, não exposição real. Mudanças em versão da oferta, revisão
da ficha, autorização ou credencial invalidam a prontidão. Correspondência
exata de endereço normalizado gera sinal administrativo, sem bloquear ou
fundir imóveis. A futura publicação real deve integrar revisão de mídia,
revalidação de credenciais, atualização pública e resolução de duplicidades.
Não há conta revisora pré-criada nem autoelevação. Solicitar ao operador
a identidade revisora separada antes de provisionar acesso local.

### Núcleo Control (aplicação independente)
O painel administrativo é um workspace Next.js separado (apps/control) e roda
em http://localhost:3001/entrar. O portal e o Pro continuam em localhost:3000.
A aplicação mantém cookie próprio com nome exclusivo e exige identidade
dedicada, confirmada e AAL2 (TOTP) nas operações privilegiadas do banco.
A instância Supabase local é compartilhada; isso **não** é isolamento completo
entre provedores de identidade. Em produção, planejar domínio próprio, HTTPS,
cookies host-only seguros (CONTROL_HTTPS=true), proteção de rede, política de
recuperação MFA e hardening antes de exposição real.

Após aplicar a migração 010, reinicie o Supabase para habilitar TOTP e execute
npm run auth:configure. Crie uma conta **exclusiva** no Supabase Studio local
(Authentication / Users), confirmada e sem perfil ou vínculo Pro. Não envie
senha pelo chat. Execute npm run control:bootstrap no Terminal, informe o
e-mail administrativo e confirme explicitamente. O bootstrap é local, não usa
segredo no aplicativo, não cria senha e não substitui um fundador existente.
Inicie npm run control:dev em nova aba do Terminal. Faça login e configure
o autenticador. AAL2 é exigido pelo banco mesmo se alguém acessar as RPCs fora
do aplicativo. A rota /admin antiga não disponibiliza mais o painel.
O Control disponibiliza indicadores reais, cadastro de organizações,
identidades administrativas somente para consulta, auditoria de verificações e
fila de exceções. Delegação de staff, financeiro, IA, recuperação MFA e
monitoramento completo ainda não implementados. Nenhum domínio real contratado.

### Catálogo local conectado ao Pro
A migração 011 cria uma projeção pública de anúncios liberados e ainda elegíveis.
Não duplica a carteira: novos pedidos em estado ready são associados a IDs
públicos aleatórios e aparecem na consulta; revogação ou revisão que invalide
a liberação retira a oferta. Agrupamento inicial conservador usa chave privada
de endereço, CEP, categoria e unidade quando necessária; não agrupa apartamentos
sem identificação numérica da unidade. Cada anunciante elegível aparece uma
vez por imóvel/modalidade, com comparação de valores sem destaque pago ou
reputação fictícia. /demonstracao mantém os exemplos antigos separados.
A busca usa filtros determinísticos com paginação. Nenhuma IA, API de contato,
avaliação real ou destaque patrocinado está ativa nesta etapa.
A projeção exclui rua, número, complemento, códigos postais, descrições livres,
contatos e fotos privadas. A otimização de novas fotos privadas é feita no
navegador e novamente no servidor (WebP, remoção de metadados e redução
proporcional para até 2400 px no maior lado). HEIC depende do navegador.
As fotos públicas ainda exigem uma esteira de derivação autorizada e revisão
de conteúdo. Não exponha o servidor local na internet.
