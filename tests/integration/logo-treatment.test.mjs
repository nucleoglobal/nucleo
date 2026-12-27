import test from 'node:test';
import assert from 'node:assert/strict';
import sharp from 'sharp';
import {treatLogoPixels,logoInk} from '../../apps/web/src/lib/logo-treatment.ts';
import {sanitizeSiteLogo} from '../../apps/web/src/lib/site-logo-processing.ts';
const w=60,h=30;
function sample(bg,fg){const p=new Uint8ClampedArray(w*h*4);for(let y=0;y<h;y++)for(let x=0;x<w;x++)p.set(x>=15&&x<45&&y>=8&&y<22?fg:bg,(y*w+x)*4);return p;}
for(const [bg,fg,tone] of [[[255,255,255,255],[25,30,40,255],'dark'],[[20,20,20,255],[255,255,255,255],'light']]){
 test(`removes uniform background and retains ${tone} brand colors`,()=>{const p=sample(bg,fg);assert.equal(treatLogoPixels(p,w,h),true);assert.equal(p[3],0);assert.deepEqual([...p.slice((10*w+20)*4,(10*w+20)*4+4)],fg);assert.equal(logoInk(p),tone);});
}
test('keeps existing transparency and complex backgrounds unchanged',()=>{for(const p of [sample([0,0,0,0],[255,255,255,255]),sample([255,255,255,255],[0,0,0,255])]){p.set([25,30,60,255],0);const copy=p.slice();assert.equal(treatLogoPixels(p,w,h),false);assert.deepEqual(p,copy);}});
test('blank image is never erased',()=>{const p=sample([255,255,255,255],[255,255,255,255]);assert.equal(treatLogoPixels(p,w,h),false);assert.equal(p[3],255);});
test('server generates lossless WebP and original option retains background',async()=>{const p=sample([255,255,255,255],[20,20,20,255]);const png=await sharp(Buffer.from(p),{raw:{width:w,height:h,channels:4}}).png().toBuffer();for(const mode of ['auto','original']){const result=await sanitizeSiteLogo(png,mode);assert.equal((await sharp(result).metadata()).format,'webp');const {data:raw,info}=await sharp(result).ensureAlpha().raw().toBuffer({resolveWithObject:true});assert.equal(raw[3],mode==='auto'?0:255);if(mode==='auto')assert.ok(info.width>w&&info.width<=1200);else assert.equal(info.width,w);const center=(Math.floor(info.height/2)*info.width+Math.floor(info.width/2))*4;assert.deepEqual([...raw.slice(center,center+4)],[20,20,20,255]);}await assert.rejects(sanitizeSiteLogo(Buffer.from('invalid')));});

test('uniform matte inside lettering is transparent and edge colors are unmixed',()=>{const p=sample([247,247,247,255],[230,20,20,255]);const edge=(12*w+15)*4;const hole=(15*w+30)*4;p.set([239,133,133,255],edge);p.set([247,247,247,255],hole);assert.equal(treatLogoPixels(p,w,h),true);assert.equal(p[hole+3],0);assert.ok(p[edge+3]>60&&p[edge+3]<200);assert.ok(p[edge+1]<80);});
test('contrast variant preserves colored ink and transparency',async()=>{const {adaptLogoContrast}=await import('../../apps/web/src/lib/logo-treatment.ts');const p=sample([0,0,0,0],[45,45,45,255]);const red=(10*w+20)*4;p.set([230,20,20,255],red);assert.equal(adaptLogoContrast(p,[17,24,39]),true);assert.deepEqual([...p.slice(red,red+4)],[230,20,20,255]);assert.equal(p[3],0);assert.ok(p[(11*w+21)*4]>180);});
test('high resolution transparent artwork stays high resolution in storage and display',async()=>{
 const width=1800,height=400;
 const input=await sharp({create:{width,height,channels:4,background:{r:5,g:10,b:15,alpha:0}}}).composite([{input:await sharp({create:{width:1700,height:240,channels:4,background:{r:180,g:25,b:35,alpha:1}}}).png().toBuffer(),left:50,top:80}]).png().toBuffer();
 for(const mode of ['original','display']){const out=await sanitizeSiteLogo(input,mode);assert.equal((await sharp(out).metadata()).width,1800);}
});
test('display of smaller transparent logo improves sampling without changing opaque ink',async()=>{
 const p=sample([0,0,0,0],[210,30,35,255]);const png=await sharp(Buffer.from(p),{raw:{width:w,height:h,channels:4}}).png().toBuffer();
 const out=await sanitizeSiteLogo(png,'display');const {data,info}=await sharp(out).ensureAlpha().raw().toBuffer({resolveWithObject:true});
 assert.equal(info.width,w*4);assert.equal(data[3],0);
 const center=(Math.floor(info.height/2)*info.width+Math.floor(info.width/2))*4;assert.deepEqual([...data.slice(center,center+4)],[210,30,35,255]);
});
