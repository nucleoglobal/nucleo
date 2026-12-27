// Conservative restoration for small, flat-color raster marks. The palette is
// measured from opaque interior pixels of the actual upload, never generated.
export function polishFlatLogo(pixels:Uint8ClampedArray,width:number,height:number){
 if(width*height<16||pixels.length!==width*height*4||Math.max(width,height)>800)return false;
 const histogram=new Map<number,{n:number;r:number;g:number;b:number}>();
 let transparent=0,core=0;
 for(let y=0;y<height;y++)for(let x=0;x<width;x++){
  const i=(y*width+x)*4,a=pixels[i+3];if(a<8){transparent++;continue;}
  if(a<248||x===0||y===0||x===width-1||y===height-1||pixels[i-1]<235||pixels[i+7]<235||pixels[i-width*4+3]<235||pixels[i+width*4+3]<235)continue;
  const r=pixels[i],g=pixels[i+1],b=pixels[i+2],key=(r>>4)*256+(g>>4)*16+(b>>4),v=histogram.get(key)??{n:0,r:0,g:0,b:0};v.n++;v.r+=r;v.g+=g;v.b+=b;histogram.set(key,v);core++;
 }
 if(transparent<width*height*.08||core<60)return false;
 const samples=[...histogram.values()].sort((a,b)=>b.n-a.n).map(v=>({n:v.n,r:v.r/v.n,g:v.g/v.n,b:v.b/v.n}));
 const dist=(r:number,g:number,b:number,c:{r:number;g:number;b:number})=>Math.hypot(r-c.r,g-c.g,b-c.b);
 const palette:typeof samples=[];
 for(const sample of samples){if(sample.n<core*.009)continue;const near=palette.find(c=>dist(sample.r,sample.g,sample.b,c)<=48);if(near){const n=near.n+sample.n;near.r=(near.r*near.n+sample.r*sample.n)/n;near.g=(near.g*near.n+sample.g*sample.n)/n;near.b=(near.b*near.n+sample.b*sample.n)/n;near.n=n;}else palette.push({...sample});if(palette.length>6)return false;}
 if(!palette.length)return false;
 let represented=0;for(const s of samples)if(palette.some(c=>dist(s.r,s.g,s.b,c)<=48))represented+=s.n;
 if(represented/core<.88)return false;
 // Require the whole visible artwork to be broadly compatible with that palette.
 let visible=0,matched=0;for(let i=0;i<pixels.length;i+=4){if(pixels[i+3]<24)continue;visible++;if(palette.some(c=>dist(pixels[i],pixels[i+1],pixels[i+2],c)<=80))matched++;}
 if(!visible||matched/visible<.88)return false;
 let changed=false;
 for(let i=0;i<pixels.length;i+=4){const a=pixels[i+3];if(a===0)continue;if(a<7){pixels[i+3]=0;continue;}
  let closest=palette[0],distance=Infinity;for(const c of palette){const d=dist(pixels[i],pixels[i+1],pixels[i+2],c);if(d<distance){distance=d;closest=c;}}
  if(distance<=80){pixels[i]=Math.round(closest.r);pixels[i+1]=Math.round(closest.g);pixels[i+2]=Math.round(closest.b);changed=true;}
 }
 return changed;
}
export function logoOutputSize(width:number,height:number){
 const scale=Math.max(1,Math.min(3,1200/Math.max(width,height)));
 return {width:Math.round(width*scale),height:Math.round(height*scale)};
}

// Restrict sharpening to partially transparent boundaries. Flat opaque ink,
// fully transparent pixels and artwork colors remain exactly as supplied.
export function refineLogoAlpha(pixels:Uint8ClampedArray,width:number,height:number){
 if(width<3||height<3||pixels.length!==width*height*4)return false;
 const alpha=new Uint8Array(width*height);
 for(let i=0;i<alpha.length;i++)alpha[i]=pixels[i*4+3];
 let changed=false;
 for(let y=1;y<height-1;y++)for(let x=1;x<width-1;x++){
  const i=y*width+x,a=alpha[i];if(a<12||a>243)continue;
  const average=(alpha[i-1]+alpha[i+1]+alpha[i-width]+alpha[i+width])/4;
  const adjustment=Math.round(Math.max(-12,Math.min(12,(a-average)*.35)));
  if(adjustment){pixels[i*4+3]=Math.max(1,Math.min(254,a+adjustment));changed=true;}
 }
 return changed;
}
