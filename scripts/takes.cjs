const fs=require('node:fs/promises'),path=require('node:path'),run=require('node:util').promisify(require('node:child_process').execFile);
const ff=process.env.FFMPEG_PATH||'/Applications/iCareFone.app/Contents/MacOS/ffmpeg';
const root='http://localhost:3000',org='e614dbd5-50e3-4762-ab92-ec19ea443553',out=path.resolve(__dirname,'../../outputs/Takes-'+Date.now());
const wait=ms=>new Promise(r=>setTimeout(r,ms));
async function capture(page,name,action){
 const session=await page.context().newCDPSession(page),frames=await fs.mkdtemp(path.join(out,'.frames-')),times=[],writes=[];
 session.on('Page.screencastFrame',({data,metadata,sessionId})=>{
 session.send('Page.screencastFrameAck',{sessionId}).catch(()=>{});
 writes.push(fs.writeFile(path.join(frames,times.length+'.jpg'),Buffer.from(data,'base64')));
 times.push(metadata.timestamp);
 });
 await session.send('Page.startScreencast',{format:'jpeg',quality:96,maxWidth:1920,maxHeight:1080});
 await wait(900);await action();await wait(1300);
 await session.send('Page.stopScreencast');await session.detach();await Promise.all(writes);
 if(times.length<3)throw Error('Captura sem movimento');
 const list=times.map((t,i)=>'file '+i+'.jpg\nduration '+(i===times.length-1?1.6:Math.max(.001,times[i+1]-t))).join('\n');
 await fs.writeFile(path.join(frames,'frames.txt'),list+'\nfile '+(times.length-1)+'.jpg\n');
 const movie=path.join(out,name+".mp4");
 const temp=movie+'.partial.mp4';
 await run(ff,['-loglevel','error','-f','concat','-i','frames.txt','-vf','fps=30,scale=1920:1080,format=yuv420p','-c:v','libx264','-crf','16','-preset','fast','-movflags','+faststart',temp],{cwd:frames});
 await run(ff,['-loglevel','error','-xerror','-i',temp,'-map','0:v:0','-f','null','-']);
 await fs.rename(temp,movie);
 console.log(movie);
 await fs.rm(frames,{recursive:true});
}
async function main(){
 await run(ff,['-version']);await fetch(root).catch(e=>{throw Error('localhost:3000 '+e.cause?.code)});
 let pw;try{pw=require('playwright')}catch{pw=require(path.join(require('node:os').homedir(),'.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/playwright'))}
 await fs.mkdir(out,{recursive:true});console.log(out);
 const browser=await pw.chromium.launch({channel:'chrome',headless:false});
 const ctx=await browser.newContext({viewport:{width:1920,height:1080},deviceScaleFactor:1});
 const login=await ctx.newPage();await login.goto(root+'/entrar?next=painel');
 console.log('Entre com uma conta de demonstração sem dados reais e abra o painel. O login fica fora do vídeo.');
 await login.waitForURL(u=>u.pathname==='/painel',{timeout:0});await login.waitForLoadState('domcontentloaded');
 const failures=[];
 async function take(id,url,why,action,guest=false){
 if(process.argv.includes('--retry')&&!/^(04|07)-/.test(id))return;
 const p=guest?await browser.newPage({viewport:{width:1920,height:1080}}):await ctx.newPage();
 try{
 p.setDefaultTimeout(7000);await p.goto(root+url,{waitUntil:'domcontentloaded',timeout:30000});
 await p.waitForTimeout(1500);if(new URL(p.url()).pathname!==url.split('?')[0])throw Error('Houve redirecionamento');
 await p.addStyleTag({content:'nextjs-portal,.crm-client,.crm-person,.crm-expanded,.valuation-report{display:none!important}'});
 await p.evaluate(()=>document.fonts.ready);
 const l=s=>p.locator(s).first();
 const focus=async el=>{await el.evaluate(e=>e.scrollIntoView({behavior:'smooth',block:'center'}));await wait(800)};
 const type=async(k,v)=>{let e=l('[name="'+k+'"]:visible');await focus(e);await e.fill('');await e.pressSequentially(v,{delay:65});await wait(350)};
 const scroll=async(y=600)=>{await p.evaluate(y=>window.scrollBy({top:y,behavior:'smooth'}),y);await wait(1700)};
 await capture(p,id,()=>action({p,l,focus,type,scroll}));
 await fs.appendFile(path.join(out,'roteiro.txt'),id+' — '+why+'\n');
 }catch(e){failures.push(id);console.error(id,e.message.slice(0,180))}finally{await p.close()}
 }
 try{
 await take('01-busca','/','O comprador descreve o que procura e ajusta os filtros.',async({l,p,focus})=>{
 await l('#property-query').pressSequentially('Apartamento em Curitiba com 2 quartos',{delay:85});
 await l('select[name=beds]').selectOption({index:2});await wait(700);
 const grid=l('.property-grid');await grid.waitFor();
 await grid.evaluate(g=>{
 const card=g.querySelector('article');if(!card)throw Error('Sem cartão de referência');
 const demo=document.createElement('div');demo.innerText='Imóveis ilustrativos';g.before(demo);
 const cards=['Batel','Água Verde','Cabral','Bigorrilho','Ecoville','Juvevê'].map((b,i)=>{
 const c=card.cloneNode(true);c.inert=true;c.querySelector('.property-preview').innerHTML='<img class="catalog-cover" src="/site-covers/0'+(i+1)+'.webp" alt="">';
 c.querySelector('.property-location').textContent=b+', Curitiba/PR · Venda';
 c.querySelector('h3').textContent='R$ '+[890,740,690,850,950,780][i]+'.000';
 c.querySelector('.property-specs').innerHTML='<span>2 quartos</span><span>'+[2,2,2,2,2,2][i]+' vagas</span><span>'+[84,79,72,88,97,80][i]+' m²</span>';
 c.querySelector('.advertisers')?.remove();return c});
 g.replaceChildren(...cards);return Promise.all([...g.querySelectorAll('img')].map(i=>i.decode()))});
 await focus(l('.results-heading'));await focus(grid);await wait(900);
 },true);
 await take('02-cadastro','/cadastro','O visitante escolhe um perfil e começa o cadastro.',async({type,l})=>{
 await l('label:has(input[name=kind])').click();await type('name','Marina Costa');await type('email','marina@example.com')},true);
 await take('03-avaliacao','/avaliar','O proprietário informa características e anexa fotos para solicitar uma avaliação.',async({type,l,p,focus})=>{
 const next=async()=>{await p.getByRole('button',{name:/Continuar/}).click();await wait(950)};
 await type('neighborhood','Água Verde');await next();await type('area','85');await type('bedrooms','2');await type('parking','1');await next();
 await l('select[name=condo]').selectOption({label:'Sim'});await type('condo_features','Piscina, academia e salão de festas');await next();
 const photos=await Promise.all([1,2,3].map(async i=>({name:'Ambiente-'+i+'.jpg',mimeType:'image/jpeg',buffer:await require('sharp')(path.resolve(__dirname,'../apps/web/public/site-covers/0'+i+'.webp')).jpeg().toBuffer()})));
 await l('.valuation-upload-zone input[type=file],.valuation-form-card input[type=file]').setInputFiles(photos);await wait(1600);await next();await focus(l('[name=phone]'));
 });
 const panel='/painel?org='+org+'&tab=';
 await take('04-carteira',panel+'inventory','O corretor localiza o imóvel pelo código ou pela foto.',async({l,type})=>{await type('q','Novo Mundo');await l('select[name=purpose]').selectOption({index:1});await wait(600);await l('.inventory-listing-line').hover()});
 await take('05-novo-imovel','/painel/imoveis/novo?org='+org,'A equipe prepara uma ficha para publicação.',async({type,scroll})=>{await type('title','Apartamento com varanda no Água Verde');await type('price','740000');await scroll();await scroll()});
 await take('06-flow',panel+'flow','O gestor escolhe como distribuir os contatos.',async({focus,l,p})=>{if(!await l('.flow-model-picker').isVisible())await p.getByRole('button',{name:'Trocar modelo'}).click();await focus(l('.flow-model-picker'));for(const b of (await p.locator('.flow-model-picker button').all()).slice(0,3)){await b.hover();await wait(900)}});
 await take('07-atendimento',panel+'crm','A equipe acompanha a fila de atendimento.',async({p,l})=>{for(const a of (await p.locator('.portfolio-status-tabs a').all()).slice(1,4)){await a.hover();await wait(500)}
 await l('.crm-search input:not([type=hidden])').pressSequentially('Marina Costa',{delay:110});await wait(800);await l('.crm-search input:not([type=hidden])').fill('')});
 await take('08-sites',panel+'sites','A imobiliária escolhe o layout e personaliza a marca.',async({p,focus,scroll})=>{const nav=p.locator('nav[aria-label="Editor de site"]');await focus(nav);await scroll(400);for(const b of (await nav.locator('button').all()).slice(1,4)){await focus(nav);await b.click();await wait(1400)}});
 await take('09-site-publico','/s/squadra-imobiliaria','O cliente navega pelo site próprio da imobiliária.',async({scroll})=>{await wait(2200);await scroll(480);await scroll(520)},true);
 await take('10-desempenho',panel+'overview','O diretor acompanha os indicadores comerciais.',async({scroll})=>{await scroll(420);await scroll(520)});
 }finally{await browser.close()}
 if(failures.length)throw Error('Revisar takes: '+failures.join(', '));
}
if(require.main===module)main().catch(e=>{console.error(e.message);process.exitCode=1});
