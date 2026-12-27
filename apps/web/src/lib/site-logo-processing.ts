import sharp from "sharp";
import {maxProcessedBytes} from "./photo-processing.ts";
import {polishFlatLogo,logoOutputSize,refineLogoAlpha} from "./logo-finish.ts";
import {treatLogoPixels,logoBounds,type LogoTreatment} from "./logo-treatment.ts";
export async function sanitizeSiteLogo(input:Uint8Array,mode:LogoTreatment|"display"="auto"){
 if(!input.byteLength||input.byteLength>maxProcessedBytes)throw new Error("Invalid logo size");
 const image=sharp(input,{limitInputPixels:25000000,failOn:"error",animated:false});
 const meta=await image.metadata();
 if(!meta.width||!meta.height||!["jpeg","png","webp"].includes(meta.format??""))throw new Error("Unsupported logo");
 const {data,info}=await image.rotate().resize({width:2400,height:2400,fit:"inside",withoutEnlargement:true}).ensureAlpha().toColourspace("srgb").raw().toBuffer({resolveWithObject:true});
 const pixels=new Uint8ClampedArray(data.buffer,data.byteOffset,data.byteLength);
 if(mode==="auto")treatLogoPixels(pixels,info.width,info.height);
 const bounds=mode==="auto"?logoBounds(pixels,info.width,info.height):{left:0,top:0,width:info.width,height:info.height};
 // Extract first, so transparent padding cannot hide a low-resolution mark.
 const raw=await sharp(data,{raw:{width:info.width,height:info.height,channels:4}}).extract(bounds).raw().toBuffer();
 const rgba=new Uint8ClampedArray(raw.buffer,raw.byteOffset,raw.byteLength);
 const transparent=rgba.some((value,i)=>i%4===3&&value<240);
 // Preserve the upload's measured palette; never repeatedly quantize already
 // processed files just because the public site requests them again.
 const polished=mode==="auto"&&polishFlatLogo(rgba,bounds.width,bounds.height);
 const longest=Math.max(bounds.width,bounds.height);
 const size=polished?logoOutputSize(bounds.width,bounds.height):
  mode==="display"&&transparent&&longest<1600?{width:Math.round(bounds.width*Math.min(4,1600/longest)),height:Math.round(bounds.height*Math.min(4,1600/longest))}:{width:bounds.width,height:bounds.height};
 let pipeline=sharp(raw,{raw:{width:bounds.width,height:bounds.height,channels:4}});
 if(size.width!==bounds.width||size.height!==bounds.height)pipeline=pipeline.resize({...size,kernel:sharp.kernel.lanczos3});
 if(mode==="display"&&transparent&&longest<800)pipeline=pipeline.sharpen({sigma:.8,m1:.1,m2:1.2,x1:2,y2:6,y3:6});
 if(mode!=="original"&&transparent&&longest<=1600){
  const finished=await pipeline.raw().toBuffer({resolveWithObject:true});
  refineLogoAlpha(new Uint8ClampedArray(finished.data.buffer,finished.data.byteOffset,finished.data.byteLength),finished.info.width,finished.info.height);
  pipeline=sharp(finished.data,{raw:{width:finished.info.width,height:finished.info.height,channels:4}});
 }
 let output=await pipeline.webp({lossless:true}).toBuffer();
 // Keep the same size ceiling even for detailed high-resolution uploads.
 if(output.byteLength>maxProcessedBytes)output=await sharp(output).resize({width:1200,height:1200,fit:"inside",withoutEnlargement:true}).webp({lossless:true}).toBuffer();
 if(output.byteLength>maxProcessedBytes)throw new Error("Processed logo too large");
 return output;
}
