import {authClient} from "../../../../../../../lib/auth/server";
import {isUuid} from "../../../../../../../lib/panel";
import {validProvider} from "../../../../../../../lib/integrations";
import {integrationSpecs,sampleXml,validIntegrationTestEvent} from "../../../../../../../lib/integration-test";

export const dynamic="force-dynamic";
const headers={"Cache-Control":"private, no-store","X-Content-Type-Options":"nosniff"};
const json=(data:object,status=200)=>Response.json(data,{status,headers});
type Context={params:Promise<{org:string;provider:string;kind:string}>};

async function authorize(context:Context){
  const {org,provider,kind}=await context.params;
  if(!isUuid(org)||!validProvider(provider)||!["xml","leads","relatorio"].includes(kind))return null;
  if(kind==="relatorio"&&!integrationSpecs[provider].group)return null;
  const client=await authClient();
  if(!client)return null;
  const {data:{user},error}=await client.auth.getUser();
  if(error||!user?.email_confirmed_at)return null;
  const access=await client.rpc("nucleo_integration_can_manage",{p_org:org});
  if(access.error||access.data!==true)return null;
  return {provider,kind};
}
export async function GET(_request:Request,context:Context){
  const target=await authorize(context);
  if(!target)return json({error:"Canal indisponível."},404);
  if(target.kind!=="xml")return new Response(null,{status:405,headers:{...headers,Allow:"POST"}});
  const xml=sampleXml(target.provider);
  if(!xml)return json({error:"Aguardando especificação oficial do XML."},501);
  return new Response(xml,{headers:{...headers,"Content-Type":"application/xml; charset=utf-8","Content-Security-Policy":"default-src 'none'; sandbox"}});
}
export async function POST(request:Request,context:Context){
  const target=await authorize(context);
  if(!target)return json({error:"Canal indisponível."},404);
  if(target.kind!=="leads"&&target.kind!=="relatorio")return new Response(null,{status:405,headers:{...headers,Allow:"GET"}});
  if(request.headers.get("origin")!==new URL(request.url).origin)return json({error:"Origem inválida."},403);
  if(request.headers.get("content-type")?.split(";")[0].trim()!=="application/json")return json({error:"Formato inválido."},415);
  // Bound streamed request bodies (including chunked requests).
  const reader=request.body?.getReader();
  if(!reader)return json({error:"Evento inválido."},400);
  const decoder=new TextDecoder("utf-8",{fatal:true});
  let body="",size=0;
  try{
    while(true){
      const {done,value}=await reader.read();
      if(done)break;
      size+=value.byteLength;
      if(size>1024){await reader.cancel();return json({error:"Evento muito grande."},413);}
      body+=decoder.decode(value,{stream:true});
    }
    body+=decoder.decode();
    if(!validIntegrationTestEvent(target.kind,JSON.parse(body)))return json({error:"Somente eventos internos de teste são permitidos."},400);
  }catch{return json({error:"Evento inválido."},400);}
  finally{reader.releaseLock();}
  return json({received:true,mode:"test",persisted:false});
}
