const path = require('node:path');
const fs = require('node:fs/promises');

const out=path.resolve(__dirname,'../../outputs');
async function main(){
 let pw;
 try {pw=require('playwright')} catch {pw=require(path.join(require('node:os').homedir(),'.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/playwright'))}
 const url='http://localhost:3000/';
 await fetch(url).catch(()=>{throw Error('O gravador não conseguiu acessar localhost:3000 neste ambiente.')});
 await fs.mkdir(out,{recursive:true});
 const browser=await pw.chromium.launch({channel:'chrome'});
 try{
 const page=await browser.newPage({viewport:{width:1920,height:1080}});
 await page.goto(url,{waitUntil:'domcontentloaded'});
 const q=page.locator('#property-query');
 await q.waitFor({timeout:15000});
 await page.addStyleTag({content:'nextjs-portal{display:none!important}'});
 await page.evaluate(()=>document.fonts.ready);
 await page.waitForTimeout(1100);
 const session=await page.context().newCDPSession(page);
 const frames=await fs.mkdtemp(path.join(require('node:os').tmpdir(),'nucleo-filme-'));
 const times=[],writes=[];
 session.on('Page.screencastFrame',({data,metadata,sessionId})=>{
 session.send('Page.screencastFrameAck',{sessionId}).catch(()=>{});
 writes.push(fs.writeFile(path.join(frames,times.length+'.jpg'),Buffer.from(data,'base64')));
 times.push(metadata.timestamp);
 });
 await session.send('Page.startScreencast',{format:'jpeg',quality:96,maxWidth:1920,maxHeight:1080});
 await page.waitForTimeout(1600);
 await q.click();
 await q.pressSequentially('Apartamento no Novo Mundo com 2 quartos',{delay:68});
 await page.waitForTimeout(1500);
 await page.evaluate(()=>document.querySelector('.home-valuation')?.scrollIntoView({behavior:'smooth',block:'center'}));
 await page.waitForTimeout(2200);
 await session.send('Page.stopScreencast');
 await Promise.all(writes);
 if(!times.length)throw Error('Nenhum quadro capturado');
 const movie=path.join(out,'Nucleo-Portal-'+Date.now()+'.mp4');
 const run=require('node:util').promisify(require('node:child_process').execFile);
 const bundled='/Applications/iCareFone.app/Contents/MacOS/ffmpeg';
 const ff=process.env.FFMPEG_PATH || (await fs.access(bundled).then(()=>bundled,()=>'ffmpeg'));
 const list=times.map((t,i)=>'file '+i+'.jpg\nduration '+(i===times.length-1?1.6:Math.max(.001,times[i+1]-t))).join('\n');
 await fs.writeFile(path.join(frames,'frames.txt'),list+'\nfile '+(times.length-1)+'.jpg\n');
 const temp=movie+'.partial.mp4';
 await run(ff,['-loglevel','error','-f','concat','-i','frames.txt','-vf','fps=30,scale=1920:1080,format=yuv420p','-c:v','libx264','-crf','16','-preset','fast','-movflags','+faststart',temp],{cwd:frames});
 await run(ff,['-loglevel','error','-xerror','-i',temp,'-map','0:v:0','-f','null','-']);
 await fs.rename(temp,movie);
 console.log(movie);
 await fs.rm(frames,{recursive:true});
 }finally{await browser.close()}
}
main().catch(e=>{console.error(e.message);process.exitCode=1});
