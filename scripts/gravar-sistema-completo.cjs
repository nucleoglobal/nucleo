/* Captura audiovisual em capítulos, sem salvar alterações profissionais.
 * Execute no Terminal local: node scripts/gravar-sistema-completo.cjs
 * Use contas exclusivamente de demonstração. Não grava a autenticação real.
 */
const fs=require('node:fs/promises'),path=require('node:path'),os=require('node:os');
const {performance}=require('node:perf_hooks');
const run=require('node:util').promisify(require('node:child_process').execFile);
const ff=process.env.FFMPEG_PATH||'/Applications/iCareFone.app/Contents/MacOS/ffmpeg';
const base='http://localhost:3000',control='http://localhost:3001';
const out=path.resolve(__dirname,'../../outputs/Gravacao-Integral-'+new Date().toISOString().replace(/[:.]/g,'-'));
const wait=ms=>new Promise(r=>setTimeout(r,ms));
const pauses={short:2200,read:4200};
let browser,guest,pro,admin,proOrg,controlPage,number=0,manifest=[],failures=[];
const clean='nextjs-portal{display:none!important} #proprietario,#angariacao,.crm-client,.crm-person,.crm-expanded,.valuation-report,.workspace-profile-avatar img {filter:blur(12px)!important} a[href^="mailto:"],a[href^="tel:"]{filter:blur(10px)!important} input[type=password]{-webkit-text-security:disc!important}';
async function setup(p){await p.addStyleTag({content:clean}).catch(()=>{});await p.evaluate(()=>document.fonts.ready).catch(()=>{});await p.waitForTimeout(1000)}
async function go(p,url){await p.bringToFront();await p.goto(url,{waitUntil:'domcontentloaded',timeout:30000});await setup(p)}
async function hold(ms=pauses.read){await wait(ms)}
async function show(p,selector){const l=p.locator(selector).first();if(!await l.isVisible().catch(()=>false))return false;await l.evaluate(e=>e.scrollIntoView({behavior:'smooth',block:'center'}));await hold();return true}
async function click(p,locator){const l=typeof locator==='string'?p.locator(locator).first():locator.first();if(!await l.isVisible().catch(()=>false)||!await l.isEnabled().catch(()=>false))return false;await l.scrollIntoViewIfNeeded();await hold(700);await l.click({timeout:4000});await setup(p);await hold();return true}
async function type(p,selector,value){const l=p.locator(selector).first();if(!await l.isVisible().catch(()=>false))return false;await l.scrollIntoViewIfNeeded();await l.click({timeout:4000});await l.fill('');await l.pressSequentially(value,{delay:65});await hold(1800);return true}
async function select(p,selector,option){const l=p.locator(selector).first();if(!await l.isVisible().catch(()=>false))return false;await l.scrollIntoViewIfNeeded();await hold(600);try{await l.selectOption(option,{timeout:2000});await hold(1800);return true}catch{return false}}
async function scroll(p){const h=await p.evaluate(()=>Math.min(720,Math.round(innerHeight*.68)));const max=await p.evaluate(()=>Math.max(0,document.documentElement.scrollHeight-innerHeight));for(let y=h;y<max+h;y+=h){const current=await p.evaluate(()=>window.scrollY);if(current>=max-8)break;await p.evaluate(v=>window.scrollBy({top:v,behavior:'smooth'}),h);await hold(3600)}}
async function redact(p){await p.evaluate(()=>{
 const patterns=[/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi,/(?:\+55\s*)?\(?\d{2}\)?\s?\d{4,5}[-\s]?\d{4}/g,/\b\d{3}\.\d{3}\.\d{3}-\d{2}\b/g,/\b\d{2}\.\d{3}\.\d{3}\/\d{4}-\d{2}\b/g,/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/gi];
 for(const l of document.querySelectorAll('td,small,p,span,strong,a,h3')){if(l.children.length)continue;const s=l.textContent;if(patterns.some(r=>{r.lastIndex=0;return r.test(s)}))l.style.filter='blur(10px)'}
 for(const l of document.querySelectorAll('input[type=email],input[type=tel],input[name*=owner],input[name*=phone],input[name*=email]'))if(l.value)l.style.filter='blur(9px)';
 }).catch(()=>{})}
async function record(p,name,description,action,{privatePage=false,mobile=false}={}){
 const id=String(++number).padStart(2,'0')+'-'+name; const dir=await fs.mkdtemp(path.join(out,'.frames-'));
 const c=await p.context().newCDPSession(p),times=[],writes=[];let started=false;let actionError='';
 const startedAt=performance.now();let endedAt;
 c.on('Page.screencastFrame',({data,sessionId})=>{c.send('Page.screencastFrameAck',{sessionId}).catch(()=>{});const n=times.length;times.push((performance.now()-startedAt)/1000);writes.push(fs.writeFile(path.join(dir,n+'.jpg'),Buffer.from(data,'base64')))});
 try{await p.bringToFront();if(privatePage)await redact(p);await c.send('Page.startScreencast',{format:'jpeg',quality:97,maxWidth:1920,maxHeight:1080});started=true;await hold(4000);
 try{await action()}catch(e){actionError=e.message.split('\n')[0];console.warn('Ação parcial:',id,actionError)}
 if(privatePage)await redact(p);await hold(4500);endedAt=(performance.now()-startedAt)/1000;
 } finally {if(started)await c.send('Page.stopScreencast').catch(()=>{});await c.detach().catch(()=>{});await Promise.all(writes)}
 if(!times.length)throw Error('Sem quadros capturados em '+id);
 const list=times.map((t,i)=>'file '+i+'.jpg\nduration '+Math.max(.033,i===times.length-1?endedAt-t:times[i+1]-t)).join('\n');
 await fs.writeFile(path.join(dir,'frames.txt'),list+'\nfile '+(times.length-1)+'.jpg\n');
 const target=name.startsWith('control-')?path.join(out,'CONTROL-INTERNO'):out;await fs.mkdir(target,{recursive:true});
 const file=path.join(target,id+'.mp4'),temp=file+'.partial.mp4',size=mobile?'390:844':'1920:1080';
 await run(ff,['-y','-loglevel','error','-f','concat','-safe','0','-i','frames.txt','-vf','fps=30,scale='+size+':flags=lanczos,setsar=1,format=yuv420p','-c:v','libx264','-crf','17','-preset','fast','-movflags','+faststart',temp],{cwd:dir});
 await run(ff,['-loglevel','error','-xerror','-i',temp,'-map','0:v:0','-f','null','-']);await fs.rename(temp,file);await fs.rm(dir,{recursive:true});
 manifest.push({file:path.relative(out,file),description,seconds:Math.round(endedAt),status:actionError?'parcial: '+actionError:'gravado'});
 console.log('OK',id,Math.round(endedAt)+'s');await fs.writeFile(path.join(out,'INDICE.json'),JSON.stringify({takes:manifest,failures},null,2));
}
async function take(ctx,name,url,description,action=scroll,opts={}){
 const p=await ctx.newPage();
 try{await go(p,url);if(new URL(p.url()).pathname!==new URL(url).pathname)throw Error('Redirecionado para '+new URL(p.url()).pathname);await record(p,name,description,()=>action(p),opts)}catch(e){console.error('FALHA',name,e.message.split('\n')[0]);failures.push({name,error:e.message.split('\n')[0]})}finally{await p.close()}
}
async function publicTakes(){
 await take(guest,'portal-home',base+'/','Portal, busca natural, filtros, catálogo e avaliação',async p=>{await type(p,'#property-query','Apartamento em Curitiba com 2 quartos');await select(p,'select[name=beds]',{index:2});await show(p,'.home-valuation');await scroll(p)});
 await take(guest,'explorar',base+'/explorar','Exploração, filtros e imóveis publicados',async p=>{await scroll(p)});
 const p=await guest.newPage();try{await go(p,base+'/');const href=await p.locator('a[href^="/imovel/"]').first().getAttribute('href',{timeout:5000});if(href)await take(guest,'ficha-publica',new URL(href,base).href,'Detalhe, fotografias, descrição, ofertas e contato',async p=>{await scroll(p)})}catch(e){failures.push({name:'ficha-publica',error:'Nenhum anúncio acessível'})}finally{await p.close()}
 await take(guest,'favoritos',base+'/','Salvar imóvel real no navegador e abrir painel de favoritos',async p=>{const hearts=p.locator('button.favorite-heart');let n=await hearts.count();for(let i=0;i<Math.min(3,n);i++){await hearts.nth(i).scrollIntoViewIfNeeded();await hold(1000);if(await hearts.nth(i).getAttribute('aria-pressed')!=='true')await hearts.nth(i).click();await hold(2200)}await click(p,'button.favorites-trigger');if(n>=2){const c=p.getByRole('button',{name:/comparar/i});await click(p,c)}});
 await take(guest,'cadastro',base+'/cadastro','Cadastro demonstrativo, sem submissão',async p=>{await click(p,'label:has(input[name=kind])');await type(p,'input[name=name]','Marina Costa');await type(p,'input[name=email]','marina@example.com');await scroll(p)});
 await take(guest,'login',base+'/entrar','Entrada demonstrativa com dados fictícios, senha mascarada, sem envio',async p=>{await type(p,'input[type=email]','gestor@example.com');await type(p,'input[type=password]','Illustracao123!');await hold()});
 const mobile=await browser.newContext({viewport:{width:390,height:844},deviceScaleFactor:1,isMobile:true,hasTouch:true});
 try{await take(mobile,'portal-celular',base+'/','Versão vertical para inserir na tela do celular',async p=>{await type(p,'#property-query','Apartamento em Curitiba com 2 quartos');await scroll(p)},{mobile:true});await take(mobile,'explorar-celular',base+'/explorar','Exploração no celular',scroll,{mobile:true})}finally{await mobile.close()}
 const pub=await guest.newPage();try{await go(pub,base+'/demonstracao/sites');await record(pub,'galeria-sites','Todos os modelos de sites disponíveis',()=>scroll(pub))}catch(e){failures.push({name:'galeria-sites',error:e.message.split('\n')[0]})}finally{await pub.close()}
 await take(guest,'site-imobiliaria',base+'/s/squadra-imobiliaria','Site publicado: mídia, busca, catálogo, cartão institucional e contato',scroll);
}
async function login(ctx,url,predicate,label){const p=await ctx.newPage();await p.goto(url);await p.bringToFront();console.log('\nFAÇA LOGIN MANUALMENTE em '+label+' com conta DE TESTE. A autenticação NÃO será gravada.');await p.waitForURL(predicate,{timeout:0});await setup(p);return p}
async function professional(){
 const org=proOrg;
 const panel=tab=>base+'/painel?org='+encodeURIComponent(org)+'&tab='+tab;
 const opts={privatePage:true};
 await take(pro,'avaliacao-gratuita',base+'/avaliar','Avaliação: localização, dados, comodidades, fotos e contato; sem enviar',async p=>{
 const next=async()=>click(p,p.getByRole('button',{name:/Continuar/i}));
 await type(p,'input[name=neighborhood]','Água Verde');await scroll(p);await next();
 await type(p,'input[name=area]','85');await type(p,'input[name=bedrooms]','2');await type(p,'input[name=parking]','1');await scroll(p);await next();
 await select(p,'select[name=condo]',{label:'Sim'});await type(p,'input[name=building_name]','Residencial Exemplo');await type(p,'textarea[name=condo_features]','Piscina, academia, sauna');await scroll(p);await next();
 const photos=await Promise.all([1,2,3].map(async i=>({name:'Ambiente-'+i+'.jpg',mimeType:'image/jpeg',buffer:await require('sharp')(path.resolve(__dirname,'../apps/web/public/site-covers/0'+i+'.webp')).jpeg().toBuffer()})));
 if(await p.locator('.valuation-upload-zone input[type=file]').count()){await p.locator('.valuation-upload-zone input[type=file]').setInputFiles(photos);await hold()}
 await scroll(p);await next();await show(p,'input[name=phone]');await scroll(p)
 },opts);
 await take(pro,'visao-geral',panel('overview'),'Indicadores, metas e escopo de desempenho',async p=>{await click(p,'.panel-menu-trigger');await click(p,'.drawer-close');await scroll(p)},opts);
 await take(pro,'notificacoes',panel('overview'),'Sino e central de notificações, sem marcar nada como lido',async p=>{await click(p,'.notification-trigger');await hold(6500)},opts);
 await take(pro,'carteira-imoveis',panel('inventory'),'Carteira geral, minha equipe e meus imóveis; busca por referência',async p=>{await scroll(p);for(const label of ['Minha equipe','Meus imóveis','Carteira geral']){await click(p,p.getByRole('link',{name:label,exact:true}));await redact(p)}await type(p,'input[name=q]','Novo Mundo');await hold()},opts);
 let detail=null;const p=await pro.newPage();try{await go(p,panel('inventory'));detail=await p.locator('a[href^="/painel/imoveis/"]:not([href*="/novo"])').first().getAttribute('href',{timeout:5000})}catch{}finally{await p.close()}
 if(detail)await take(pro,'ficha-cadastrada',new URL(detail,base).href,'Ficha real, fotos, publicação, canais, informações privadas protegidas',scroll,opts);
 await take(pro,'cadastro-imovel',base+'/painel/imoveis/novo?org='+org,'Ficha de cadastro, localização, metragens, valores, condomínio, descrição por IA, fotos e canais; sem salvar',async p=>{
 for(const [field,value] of Object.entries({title:'Apartamento com varanda no Água Verde',city:'Curitiba',street:'Rua de demonstração',street_number:'100',neighborhood:'Água Verde',area_m2:'85',bedrooms:'2',suites:'1',parking:'1',price:'740000'}))await type(p,'[name="'+field+'"]:visible',value);
 await select(p,'select[name=uf]',{label:'PR'});await select(p,'select[name=condo_status]',{value:'yes'});await type(p,'input[name=building_name]','Residencial Exemplo');await type(p,'textarea[name=condo_other]','SPA, sauna, marketplace e academia');await show(p,'#listing-description');await scroll(p);await p.evaluate(()=>window.scrollTo({top:0,behavior:'smooth'}));await hold();await scroll(p)
 },opts);
 await take(pro,'flow',panel('flow'),'Flow global/equipe, escolha de modelos, editor, comando por texto e prévia; sem ativar e sem chamar IA',async p=>{
 await show(p,'.flow-hero');if(!await p.locator('.flow-model-picker').isVisible())await click(p,p.getByRole('button',{name:'Trocar modelo'}));
 for(const label of ['Plantão por horário','Roleta sequencial','Por tipo de imóvel']){const l=p.locator('.flow-model-option').filter({hasText:label});await click(p,l);await hold(2800)}
 await type(p,'.flow-composer textarea','Flow, organize uma roleta de vendas das 18h às 22h com os corretores de plantão.');await scroll(p)
 },opts);
 await take(pro,'atendimentos',panel('crm'),'Central de atendimentos, escopos, filtros e atrasos',async p=>{await scroll(p);const links=p.locator('.portfolio-status-tabs a');for(let i=0;i<Math.min(4,await links.count());i++){await click(p,links.nth(i));await redact(p)}},opts);
 for(const [tab,name,desc] of [['team','estrutura','Equipes, gestão e membros'],['permissions','permissoes','Permissões, papéis e aprovação'],['deals','negocios','Negócios, filtros, estágios e abertura'],['finance','financeiro','Comissões, repasses e gestão financeira'],['valuation','avaliacao-profissional','Avaliações profissionais e histórico'],['reputation','reputacao','Avaliações, reputação e feedback'],['integrations','integracoes','Hub de integração e canais de publicação']]){
 await take(pro,name,panel(tab),desc,async p=>{await scroll(p);if(tab==='deals')await click(p,p.getByRole('button',{name:/Novo negócio|Abrir negócio/i}));},opts)
 }
 await take(pro,'editor-sites',panel('sites'),'Editor de sites: todos os estágios, modelos, identidade, mídia, dados institucionais e domínio',async p=>{
 const nav=p.locator('nav[aria-label="Editor de site"]');const bs=nav.locator('button');for(let i=0;i<await bs.count();i++){await click(p,bs.nth(i));await scroll(p);await hold(2000)}
 },opts);
 await take(pro,'preview-site',base+'/painel/sites/preview/'+org,'Pré-visualização completa do site da imobiliária',scroll,opts);
 await take(pro,'credencial',base+'/painel/verificacao?org='+org,'Verificação profissional, sem enviar documentos',scroll,opts);
 await take(pro,'perfil',base+'/conta','Perfil e foto; credenciais fora da gravação',scroll,opts);
}
async function controlTakes(){const p=controlPage;try{
 const nav=p.locator('nav[aria-label="Administração"] button');const n=await nav.count();for(let i=0;i<n;i++){
 const b=nav.nth(i);const title=(await b.innerText()).trim();await b.click();await setup(p);await redact(p);await p.evaluate(()=>window.scrollTo(0,0));await record(p,'control-'+title.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/[^a-z0-9]+/g,'-'),'Control: '+title,()=>scroll(p),{privatePage:true});
 }
 }finally{await p.close()}}
async function main(){
 await run(ff,['-version']);for(const u of [base,control]){const r=await fetch(u).catch(e=>{throw Error('Servidor inacessível: '+u+' / '+e.cause?.code)});if(!r.ok)console.warn(u,r.status)}
 let pw;try{pw=require('playwright')}catch{pw=require(path.join(os.homedir(),'.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/playwright'))}
 await fs.mkdir(out,{recursive:true});console.log('Arquivos em '+out);console.log('Atenção: utilize apenas contas/dados de demonstração. A pasta CONTROL-INTERNO não deve ser compartilhada sem revisão manual de privacidade.');
 browser=await pw.chromium.launch({channel:'chrome',headless:false});
 try{guest=await browser.newContext({viewport:{width:1920,height:1080},deviceScaleFactor:1});pro=await browser.newContext({viewport:{width:1920,height:1080},deviceScaleFactor:1});admin=await browser.newContext({viewport:{width:1920,height:1080},deviceScaleFactor:1});
 const logged=await login(pro,base+'/entrar?next=painel',u=>u.pathname==='/painel','Núcleo Pro (diretor)');
 proOrg=new URL(logged.url()).searchParams.get('org')||'e614dbd5-50e3-4762-ab92-ec19ea443553';
 await logged.close();
 if(!process.argv.includes('--sem-control'))controlPage=await login(admin,control+'/entrar',u=>u.pathname==='/dashboard','Núcleo Control (fundador; autenticação de dois fatores)');
 console.log('Autenticações concluídas. Agora a gravação é automática; não interaja com o Chrome aberto pelo gravador.');
 await publicTakes();await professional();if(controlPage)await controlTakes();
 }finally{
 await browser.close();await fs.writeFile(path.join(out,'INDICE.json'),JSON.stringify({takes:manifest,failures},null,2));
 const index=manifest.map(v=>v.file+' | '+v.seconds+'s | '+v.status+' | '+v.description).join('\n');await fs.writeFile(path.join(out,'INDICE.txt'),index+'\n\nFalhas (regravar):\n'+JSON.stringify(failures,null,2)+'\n');
 console.log('\nFinalizado: '+manifest.length+' takes; '+failures.length+' falhas. Pasta: '+out)
 }
}
main().catch(e=>{console.error(e);process.exitCode=1});
