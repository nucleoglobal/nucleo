import {validateIntent} from "../../../../lib/search-intent";
import {validViewport} from "../../../../lib/property-map";
import {mapViewport} from "../../../../lib/catalog-server";
export const dynamic="force-dynamic";
export async function POST(request:Request){
 const headers={"Cache-Control":"no-store","X-Robots-Tag":"noindex"};
 if(Number(request.headers.get("content-length")??0)>8192)return Response.json({error:"Consulta inválida."},{status:400,headers});
 try{
  const raw=await request.text();if(raw.length>8192)throw new Error();
  const body=JSON.parse(raw);if(!validateIntent(body.intent)||!validViewport(body.bounds)||!Number.isSafeInteger(body.page)||body.page<1||body.page>1000000)throw new Error();
  const data=await mapViewport(body.intent,body.bounds,body.page);
  return data?Response.json(data,{headers}):Response.json({error:"Mapa indisponível."},{status:503,headers});
 }catch{return Response.json({error:"Consulta inválida."},{status:400,headers});}
}
