import {NextResponse} from "next/server";
import {createClient} from "@supabase/supabase-js";
import {authConfig} from "../../../../lib/auth/config";
import {publicSearchRegions} from "../../../../lib/catalog-server";
import {validSiteSlug,type SiteMeta} from "../../../../lib/agency-sites";
import {canInterpretPublicQuery,flowSearchSchema,mergeFlowSearch,searchInstructions} from "../../../../lib/flow-search-contract";
import {flowSearchSecret,signSearchIntent,visitorDigest} from "../../../../lib/flow-search-token";
import {invokePublicSearch} from "../../../../lib/flow-engine";
export const dynamic="force-dynamic";
const fallback=()=>NextResponse.json({token:null},{headers:{"Cache-Control":"private, no-store"}});
async function boundedBody(req:Request):Promise<unknown>{
 const reader=req.body?.getReader();if(!reader)return null;const chunks:Uint8Array[]=[];let size=0;
 try{while(true){const {value,done}=await reader.read();if(done)break;if(value){size+=value.byteLength;if(size>2048){await reader.cancel();return null;}chunks.push(value);}}return JSON.parse(Buffer.concat(chunks).toString("utf8"));}catch{return null;}finally{reader.releaseLock();}
}
export async function POST(req:Request){
 try{
  const cfg=authConfig(),secret=flowSearchSecret();if(!cfg||!secret||!process.env.FLOW_OPENAI_API_KEY||!(process.env.FLOW_SEARCH_MODEL??process.env.FLOW_OPENAI_MODEL))return fallback();
  const url=new URL(req.url),host=req.headers.get("host"),origin=req.headers.get("origin");
  if(!host||!origin||new URL(origin).host!==host||req.headers.get("sec-fetch-site")==="cross-site"||!req.headers.get("content-type")?.toLowerCase().startsWith("application/json"))return fallback();
  // Development has one shared local bucket. Production requires a configured
  // trusted ingress that removes incoming copies and overwrites its IP header.
  const local=process.env.NODE_ENV!=="production"&&/^(localhost|127\.0\.0\.1)(:\d+)?$/.test(host)&&/^http:\/\/(localhost|127\.0\.0\.1):54321\/?$/.test(cfg.url);
  if(!local&&new URL(origin).protocol!=="https:")return fallback();
  const header=process.env.FLOW_SEARCH_TRUSTED_IP_HEADER;
  const trusted=process.env.FLOW_SEARCH_TRUST_PROXY==="true"&&header&&/^[a-z][a-z0-9-]{2,60}$/.test(header)?req.headers.get(header):null;
  const visitor=visitorDigest(secret,local?"127.0.0.1":trusted??"");
  if(!visitor)return fallback();
  const body=await boundedBody(req);if(!body||typeof body!=="object"||Array.isArray(body)||Object.keys(body).join(",")!=="query")return fallback();
  const q=(body as {query?:unknown}).query;if(typeof q!=="string"||!canInterpretPublicQuery(q))return fallback();
  const query=q.trim(),slug=url.searchParams.get("slug");
  if(slug!==null&&!validSiteSlug(slug))return fallback();
  const regionRows=slug===null?await publicSearchRegions():[];
  let regions:typeof regionRows|string[]=regionRows;
  if(slug!==null){const c=createClient(cfg.url,cfg.key,{auth:{persistSession:false,autoRefreshToken:false}});const r=await c.rpc("nucleo_site_public",{p_slug:slug});if(r.error||!r.data)return fallback();regions=(r.data as SiteMeta).regions;}
  const candidates=[...new Set(regions.flatMap(r=>typeof r==="string"?[r]:[r.neighborhood,r.city]))].filter(Boolean).slice(0,150);
  const result=await invokePublicSearch({visitor,instructions:searchInstructions,input:{query,localidades:candidates},schema:flowSearchSchema,validate:value=>mergeFlowSearch(query,regions,value)});
  if(!result||result.empty)return fallback();
  return NextResponse.json({token:signSearchIntent(secret,query,slug??"portal",result)},{headers:{"Cache-Control":"private, no-store"}});
 }catch{console.warn("[Flow:search] Interpretation unavailable");return fallback();}
}
