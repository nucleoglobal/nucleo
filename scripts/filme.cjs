const sharp=require('sharp'),fs=require('node:fs'),path=require('node:path'),{execFileSync:run}=require('node:child_process');
process.chdir(path.resolve(__dirname,'../..'));
const ff=process.env.FFMPEG_PATH||'/Applications/iCareFone.app/Contents/MacOS/ffmpeg',dir=fs.mkdtempSync('work/filme-')+'/',pub='nucleo/apps/web/public/';
const encode=(...a)=>run(ff,['-loglevel','error','-xerror',...a],{stdio:'inherit'});
const txt=(x,y,t,s=32,c='#ffffff',w=500)=>`<text x="${x}" y="${y}" font-family="Arial" font-size="${s}" font-weight="${w}" fill="${c}">${t}</text>`;
const box=(x,y,w,h,c='#192038')=>`<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${c}" rx="22"/>`;
const violet='#b6a2ff', files=[];
async function shot(label,title,content,video,seconds=5){
const n=dir+files.length;
let body=box(-40,-40,2000,1200,video?'#090d19aa':'#090d19')+txt(115,104,'núcleo.',50,'white',700)+txt(115,217,label,27,violet,700)+txt(110,317,title,72,'white',700)+content;
await sharp(Buffer.from(`<svg width="1920" height="1080" xmlns:xlink="http://www.w3.org/1999/xlink" xmlns="http://www.w3.org/2000/svg">${body}</svg>`)).png().toFile(n+'.png');
const input=video?['-i',pub+'site-videos/'+video+'.mp4','-i',n+'.png','-filter_complex','[0:v]scale=1920:1080,setsar=1[bg];[bg][1:v]overlay=0:0']:['-loop','1','-framerate','30','-i',n+'.png','-vf','setsar=1'];
render(n,input,seconds)}
function render(n,input,s){encode(...input,'-t',String(s),'-r','30','-an','-pix_fmt','yuv420p','-c:v','libx264','-preset','veryfast','-crf','17','-video_track_timescale','15360',n+'.mp4');files.push(n+'.mp4')}
async function main(){
await shot('CURITIBA   /   PORTAL + CRM','Onde começa uma venda?',txt(115,410,'Na busca de quem quer comprar. Ou na avaliação de quem quer vender.',39),'architecture',4);
render(dir+'portal',['-i',process.argv[2]||'outputs/Nucleo-Portal-Final.mp4','-vf','setsar=1'],5.3);
let grid='';
for(const [i,b] of ['Batel','Água Verde','Cabral','Bigorrilho','Ecoville','Juvevê'].entries()){
let x=115+i%3*565,y=370+Math.floor(i/3)*336;
let img=await sharp(pub+'site-covers/0'+(i+1)+'.webp').resize(540,220).jpeg().toBuffer();
grid+=box(x,y,540,310)+`<image x="${x}" y="${y}" width="540" height="220" xlink:href="data:image/jpeg;base64,${img.toString('base64')}"/>`+txt(x+20,y+274,b,30)+txt(x+290,y+274,'R$ '+[890,740,690,850,950,780][i]+'.000',31,violet,700)}
await shot('PORTAL   /   IMÓVEIS ILUSTRATIVOS','Seis opções em Curitiba',grid,null,4);
const rows=a=>a.map(([k,v],i)=>box(115,397+i*175,1680,144)+txt(155,486+i*175,k,40,violet,700)+txt(720,486+i*175,v,36)).join('');
await shot('NÚCLEO PRO   /   FLUXO ILUSTRATIVO','Quem atende cada cliente?',rows([['Núcleo Flow','O gerente define a distribuição por equipe.'],['Atendimentos','O corretor recebe o contato e abre o WhatsApp.'],['Gestão','Após 15 minutos sem resposta, a gestão recebe um alerta.']]),null,6);
await shot('CAPTAÇÃO   /   CORRETAGEM PRÓPRIA','Quanto vale o meu imóvel?',txt(115,440,'O proprietário envia fotos e dados para avaliação gratuita.',40)+txt(115,510,'Com autorização, a equipe pode negociar a venda e receber comissão.',40),'pool',6);
await shot('ASSINATURAS   /   PREÇOS PROPOSTOS POR IMOBILIÁRIA','Como o Núcleo gera receita',rows([['CRM','R$ 297 por mês'],['Portal','Gratuito no início. Depois, R$ 67 por mês.'],['Avaliação automática','R$ 50 por mês para até 20 avaliações.']]),null,6);
await shot('EXPANSÃO PLANEJADA   /   CRÉDITO','Home Equity e financiamento',txt(115,435,'O cliente solicita crédito com garantia de imóvel ou financiamento para compra.',37)+txt(115,510,'Um consultor acompanha a proposta até a liberação do crédito.',37)+txt(115,820,'Comissões hipotéticas sobre o valor liberado',31,violet)+txt(115,900,'4% em Home Equity     /     1% em financiamento',50,'white',700),'interiors',8);
await shot('NÚCLEO   /   CURITIBA','Da primeira busca à assinatura.',txt(115,433,'Portal, site da imobiliária e CRM no mesmo lugar.',42),'aerial',4);
fs.writeFileSync(dir+'list',files.map(f=>"file '"+path.basename(f)+"'").join('\n'));
let out='outputs/Nucleo-Previa-'+Date.now()+'.mp4';
encode('-f','concat','-i',dir+'list','-c','copy','-movflags','+faststart',out);
encode('-i',out,'-f','null','-');console.log(out)}
main().catch(e=>{console.error(e.message);process.exitCode=1})
