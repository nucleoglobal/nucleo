import sharp from "sharp";
export const maxProcessedBytes=5*1024*1024;
export async function sanitizePhoto(input:Uint8Array):Promise<Buffer>{
 // Decode and regenerate the image. WebP output drops EXIF/IPTC/XMP by default.
 // Pixel ceiling is a decoder resource safety bound, not a per-listing quota.
 const image=sharp(input,{limitInputPixels:50000000,failOn:"error",animated:false});
 const meta=await image.metadata();
 if(!meta.width||!meta.height||!["jpeg","png","webp"].includes(meta.format??""))throw new Error("Unsupported image");
 const output=await image.rotate().resize({width:2400,height:2400,fit:"inside",withoutEnlargement:true}).webp({quality:84}).toBuffer();
 if(output.length>maxProcessedBytes)throw new Error("Processed image too large");
 return output;
}
