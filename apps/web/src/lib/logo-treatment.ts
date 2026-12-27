// A bounded, conservative background remover for flat, uniform logo canvases.
// No brand recoloring, generative editing or network access.
export type LogoTreatment = "auto" | "original";
export function treatLogoPixels(pixels:Uint8ClampedArray,width:number,height:number){
 const count=width*height;
 if(width<2||height<2||pixels.length!==count*4)return false;
 const corners=[0,width-1,(height-1)*width,count-1];
 const bg=[0,1,2].map(c=>Math.round(corners.reduce((sum,i)=>sum+pixels[i*4+c],0)/4));
 const distance=(i:number)=>Math.max(Math.abs(bg[0]-pixels[4*i]),Math.abs(bg[1]-pixels[4*i+1]),Math.abs(bg[2]-pixels[4*i+2]));
 if(corners.some(i=>pixels[i*4+3]<250||distance(i)>18))return false;
 let border=0,matching=0;
 const near=(i:number)=>pixels[i*4+3]>=250&&distance(i)<=24;
 for(let y=0;y<height;y++)for(let x=0;x<width;x++)if(y===0||x===0||y===height-1||x===width-1){border++;if(near(y*width+x))matching++;}
 if(matching/border<.9)return false;
 // Respect existing transparency, including semi-transparent antialiased edges.
 for(let i=3;i<pixels.length;i+=4)if(pixels[i]<250)return false;
 const visited=new Uint8Array(count),queue=new Int32Array(count);let head=0,tail=0;
 const enqueue=(i:number)=>{if(!visited[i]&&near(i)){visited[i]=1;queue[tail++]=i;}};
 for(let x=0;x<width;x++){enqueue(x);enqueue((height-1)*width+x);}
 for(let y=0;y<height;y++){enqueue(y*width);enqueue(y*width+width-1);}
 while(head<tail){const i=queue[head++],x=i%width;if(x>0)enqueue(i-1);if(x<width-1)enqueue(i+1);if(i>=width)enqueue(i-width);if(i<count-width)enqueue(i+width);}
 // Keep ambiguous or effectively blank images exactly as received.
 if(tail/count<.08||tail/count>.995)return false;
 // Matching matte inside lettering and open symbols is also background.
 // Identical foreground and background colors cannot be distinguished from a
 // flattened raster: the original mode is always available in that case.
 for(let i=0;i<count;i++)if(near(i))visited[i]=1;
 // Unmix the background from anti-aliased edge pixels instead of turning
 // partially covered pixels into opaque white outlines. Estimate ink from
 // nearby strong pixels, and only use estimates that fit the measured color.
 const original=pixels.slice();
 for(let i=0;i<count;i++){
  if(visited[i]){pixels[i*4+3]=0;continue;}
  const x=i%width,y=Math.floor(i/width),d=distance(i);
  if(d<25||d>220)continue;
  let edge=false;
  for(let dy=-3;dy<=3&&!edge;dy++)for(let dx=-3;dx<=3;dx++){const nx=x+dx,ny=y+dy;if(nx>=0&&nx<width&&ny>=0&&ny<height&&visited[ny*width+nx]){edge=true;break;}}
  if(!edge)continue;
  const b=i*4,v=[original[b]-bg[0],original[b+1]-bg[1],original[b+2]-bg[2]];
  let best:{alpha:number;rgb:number[];score:number}|null=null;
  for(let dy=-5;dy<=5;dy++)for(let dx=-5;dx<=5;dx++){
   const nx=x+dx,ny=y+dy;if(nx<0||ny<0||nx>=width||ny>=height)continue;const k=ny*width+nx;if(visited[k])continue;
   const off=k*4,c=[original[off],original[off+1],original[off+2]],f=c.map((value,j)=>value-bg[j]);
   if(Math.max(...f.map(Math.abs))<Math.max(85,d+18))continue;
   const norm=f.reduce((sum,z)=>sum+z*z,0),alpha=v.reduce((sum,z,j)=>sum+z*f[j],0)/norm;
   if(alpha<=.04||alpha>=.94)continue;
   const error=Math.sqrt(v.reduce((sum,z,j)=>sum+(z-alpha*f[j])**2,0));
   if(error>28)continue;
   const score=error+.35*Math.hypot(dx,dy)-9*(1-alpha);
   if(!best||score<best.score)best={alpha,rgb:c,score};
  }
  if(best){for(let c=0;c<3;c++)pixels[b+c]=Math.max(0,Math.min(255,Math.round(bg[c]+v[c]/best.alpha)));pixels[b+3]=Math.round(255*best.alpha);}
  else if(d<100){const alpha=Math.max(.08,d/180);for(let c=0;c<3;c++)pixels[b+c]=Math.max(0,Math.min(255,Math.round(bg[c]+v[c]/alpha)));pixels[b+3]=Math.round(255*alpha);}
 }
 return true;
}
export function logoInk(pixels:Uint8ClampedArray):"light"|"dark"|"mixed"{
 let light=0,dark=0,total=0,transparent=0;
 for(let i=0;i<pixels.length;i+=4){if(pixels[i+3]<100){transparent++;continue;}const l=.2126*pixels[i]+.7152*pixels[i+1]+.0722*pixels[i+2];total++;if(l>180)light++;if(l<85)dark++;}
 if(!total||transparent<pixels.length/4*.03)return "mixed";
 return light/total>.72?"light":dark/total>.72?"dark":"mixed";
}

// Retain a small breathing margin around artwork, not the whole transparent canvas.
export function logoBounds(pixels:Uint8ClampedArray,width:number,height:number){
 let left=width,top=height,right=-1,bottom=-1;
 for(let y=0;y<height;y++)for(let x=0;x<width;x++)if(pixels[(y*width+x)*4+3]>0){left=Math.min(left,x);right=Math.max(right,x);top=Math.min(top,y);bottom=Math.max(bottom,y);}
 if(right<left||bottom<top)return {left:0,top:0,width,height};
 const pad=Math.ceil(Math.max(right-left+1,bottom-top+1)*.04);
 left=Math.max(0,left-pad);top=Math.max(0,top-pad);right=Math.min(width-1,right+pad);bottom=Math.min(height-1,bottom+pad);
 return {left,top,width:right-left+1,height:bottom-top+1};
}

// Display-only contrast variant. Preserve colored brand marks and the saved image.
// Change only neutral ink when it is unreadable against the chosen theme.
export function adaptLogoContrast(pixels:Uint8ClampedArray,background:[number,number,number]){
 const luma=(r:number,g:number,b:number)=>.2126*r+.7152*g+.0722*b;
 const bg=luma(...background);if(bg>95&&bg<175)return false;
 let transparent=0;for(let i=3;i<pixels.length;i+=4)if(pixels[i]<100)transparent++;
 if(transparent<pixels.length/4*.025)return false;
 let changed=false;
 for(let i=0;i<pixels.length;i+=4){if(!pixels[i+3])continue;const r=pixels[i],g=pixels[i+1],b=pixels[i+2],l=luma(r,g,b);if(Math.max(r,g,b)-Math.min(r,g,b)>24)continue;
  if(bg<=95&&l<=125){const v=Math.round(230-l*.18);pixels[i]=pixels[i+1]=pixels[i+2]=v;changed=true;}
  else if(bg>=175&&l>=190){const v=Math.round(55+(255-l)*.22);pixels[i]=pixels[i+1]=pixels[i+2]=v;changed=true;}
 }
 return changed;
}
