import {controlClient,getControlIdentity} from "../../../../../lib/auth";
import sharp from "sharp";
export const runtime="nodejs";
export const dynamic="force-dynamic";
const headers={"Cache-Control":"private, no-store","X-Content-Type-Options":"nosniff","Referrer-Policy":"no-referrer"};
export async function GET(_request:Request,{params}:{params:Promise<{id:string;slot:string}>}){
 const {id,slot}=await params;if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(id)||!(/^(0[1-9]|1[0-9]|2[0-5])$/.test(slot)))return new Response(null,{status:404,headers});
 const client=await controlClient();if(!client)return new Response(null,{status:404,headers});
 const identity=await getControlIdentity(client);if(identity?.role!=="founder"||identity.aal!=="aal2")return new Response(null,{status:404,headers});
 const r=await client.storage.from("nucleo-valuation-photos").download(id+"/"+slot);
 if(r.error||!r.data||r.data.size>5242880)return new Response(null,{status:404,headers});
 try{const original=sharp(new Uint8Array(await r.data.arrayBuffer()),{limitInputPixels:50000000,failOn:"error",animated:false});const meta=await original.metadata();if(meta.format!=="webp")return new Response(null,{status:404,headers});const safe=await original.rotate().resize({width:2400,height:2400,fit:"inside",withoutEnlargement:true}).webp({quality:84}).toBuffer();return new Response(new Uint8Array(safe),{headers:{...headers,"Content-Type":"image/webp","Content-Disposition":"inline"}});}catch{return new Response(null,{status:404,headers});}
}
