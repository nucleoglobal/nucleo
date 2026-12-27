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

export async function inventoryThumbnail(input:Uint8Array):Promise<Buffer>{
 if(input.byteLength>maxProcessedBytes)throw new Error("Image too large");
 return sharp(input,{limitInputPixels:50000000,failOn:"error",animated:false})
  .rotate().resize({width:400,height:300,fit:"cover",withoutEnlargement:true}).webp({quality:76}).toBuffer();
}

// Decode into a square, metadata-free WebP; reject non-image and oversized inputs.
export async function sanitizeProfilePhoto(input:Uint8Array):Promise<Buffer>{
 if(input.byteLength>5*1024*1024)throw new Error("Image too large");
 const image=sharp(input,{limitInputPixels:25000000,failOn:"error",animated:false});
 const meta=await image.metadata();
 if(!meta.width||!meta.height||!["jpeg","png","webp"].includes(meta.format??""))throw new Error("Unsupported image");
 const output=await image.rotate().resize({width:512,height:512,fit:"cover",position:"centre"}).webp({quality:84}).toBuffer();
 if(output.byteLength>1024*1024)throw new Error("Processed image too large");
 return output;
}
