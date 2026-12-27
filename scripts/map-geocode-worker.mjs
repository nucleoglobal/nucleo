// Dedicated server-side job. No service credentials or geocoding requests in public visitors' browsers.
import {createClient} from "@supabase/supabase-js";
import {existsSync} from "node:fs";
import {setTimeout as sleep} from "node:timers/promises";
if (existsSync("apps/web/.env.local")) process.loadEnvFile("apps/web/.env.local");
const url=process.env.NEXT_PUBLIC_SUPABASE_URL;
const service=process.env.SUPABASE_MAP_SERVICE_ROLE_KEY||process.env.SUPABASE_MEDIA_SERVICE_ROLE_KEY;
const key=process.env.NUCLEO_MAPTILER_GEOCODING_KEY||process.env.NUCLEO_MAPTILER_PUBLIC_KEY;
const daily=Number(process.env.NUCLEO_MAP_GEOCODE_DAILY_ADDRESSES??100);
const watch=process.argv.includes("--watch");
if(!url||!service||!key||!Number.isSafeInteger(daily)||daily<1||daily>10000){
 console.error("Núcleo: configure as credenciais do worker e a cota de geocodificação (1 a 10.000 endereços/dia).");process.exit(1);
}
const db=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false}});
const fold=v=>String(v??"").normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase();
const valid=c=>Array.isArray(c)&&Number.isFinite(c[0])&&Number.isFinite(c[1])&&c[0]>=-74&&c[0]<=-28&&c[1]>=-34&&c[1]<=6;
function match(features,a,streetOnly){
 const street=fold(a.street).replace(/^(rua|avenida|av\.?|travessa|alameda|rodovia)\s+/,"").trim(),neighborhood=fold(a.neighborhood);
 let fallback=null;
 for(const f of features){
  const c=f.center;if(!valid(c))continue;
  const location=fold([f.place_name,...(Array.isArray(f.context)?f.context.map(x=>x.text):[])].join(" "));
  if(!location.includes(fold(a.city)))continue;
  const type=String(f.place_type?.[0]??"");
  const exact=type==="address"&&String(f.address??"")===a.street_number&&street&&location.includes(street);
  if(exact)return {lat:c[1],lng:c[0],approximate:false};
  if(!fallback&&(!streetOnly&&["address","road"].includes(type)&&street&&location.includes(street)||["neighbourhood","locality"].includes(type)&&neighborhood&&location.includes(neighborhood)))fallback={lat:c[1],lng:c[0],approximate:true};
 }
 return fallback;
}
async function lookup(q,types){
 await sleep(1000);
 const params=new URLSearchParams({key,country:"br",language:"pt",limit:"5",types});
 const controller=new AbortController(),timer=setTimeout(()=>controller.abort(),12000);
 try{
  const response=await fetch("https://api.maptiler.com/geocoding/"+encodeURIComponent(q)+".json?"+params,{signal:controller.signal});
  if(!response.ok)throw Object.assign(new Error("geocoding unavailable"),{providerStatus:response.status});
  const data=await response.json();return Array.isArray(data.features)?data.features:[];
 }finally{clearTimeout(timer);}
}
async function locate(a){
 const full=[a.street+" "+a.street_number,a.neighborhood,a.city,a.uf,a.postal_code,"Brasil"].filter(Boolean).join(", ");
 const result=match(await lookup(full,"address,road,neighbourhood,locality"),a,false);
 if(result)return result;
 if(a.neighborhood)return match(await lookup([a.neighborhood,a.city,a.uf,"Brasil"].join(", "),"neighbourhood,locality"),a,true);
 return null;
}
async function finish(a,status,point){
 const r=await db.rpc("nucleo_map_geocode_finish",{p_address_key:a.address_key,p_lease_token:a.lease_token,p_status:status,p_lat:point?.lat??null,p_lng:point?.lng??null,p_approximate:point?.approximate??null});
 if(r.error||r.data!==true)throw new Error("Não foi possível registrar a geocodificação.");
}
async function batch(){
 // small claims ensure a provider quota/error never reserves a large batch unnecessarily.
 const r=await db.rpc("nucleo_map_geocode_claim",{p_limit:5,p_daily_limit:daily});
 if(r.error||!Array.isArray(r.data))throw new Error("Fila de localização indisponível. Confira as migrações.");
 const jobs=r.data;let resolved=0,unmatched=0,failed=0;
 for(let i=0;i<jobs.length;i++){
  const a=jobs[i];let position;
  try{position=await locate(a);}
  catch(e){
   await finish(a,"retry",null);failed++;
   // Avoid flooding provider during authentication, quota or network errors.
   for(const remaining of jobs.slice(i+1))await finish(remaining,"retry",null);
   console.error("Núcleo: geocodificação interrompida. Confira a chave, a conexão e a cota do provedor."+(e.providerStatus?" HTTP "+e.providerStatus+".":""));
   return {count:jobs.length,resolved,unmatched,failed,blocked:true};
  }
  if(position){await finish(a,"resolved",position);resolved++;}else{await finish(a,"not_found",null);unmatched++;}
 }
 return {count:jobs.length,resolved,unmatched,failed,blocked:false};
}
try{
 let processed=0,resolved=0,unmatched=0;
 do{
  const b=await batch();processed+=b.count;resolved+=b.resolved;unmatched+=b.unmatched;
  if(b.count)console.log("Núcleo: "+processed+" endereços processados nesta execução, "+resolved+" localizados, "+unmatched+" sem correspondência.");
  if(b.blocked){if(!watch){process.exitCode=1;break;}await sleep(300000);continue;}
  if(!b.count){if(!watch)break;await sleep(60000);}
 }while(watch||processed<daily);
 if(!process.exitCode)console.log("Núcleo: sincronização geográfica concluída (respeitada a cota diária).");
}catch(e){console.error("Núcleo: "+(e.message?.startsWith("Fila")||e.message?.startsWith("Não foi")?e.message:"Falha na sincronização geográfica."));process.exitCode=1;}
