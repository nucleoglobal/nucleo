// SERVER ONLY: professional actions and explicitly submitted public search share the gateway.
import {createClient} from "@supabase/supabase-js";
import {authConfig} from "./auth/config";
import {isUuid} from "./panel";
export type FlowFeature="distribution"|"sites"|"description";
type Usage={input:number|null;output:number|null};
import {professionalModelRoute} from "./flow-model-route";
type ProviderResult={value:unknown;usage:Usage};
type Provider={name:string;generate(input:{model:string;instructions:string;input:string;schema:object;schemaName:string;maxOutput:number;timeoutMs?:number;reasoningEffort?:"none"}):Promise<ProviderResult>};
const unavailable="Não foi possível gerar a proposta agora. Tente novamente em instantes.";
const asTokenCount=(v:unknown)=>typeof v==="number"&&Number.isSafeInteger(v)&&v>=0&&v<=100000000?v:null;
function pricedUsage(u:Usage,feature:FlowFeature|"search"):number|null{
 const prefix=feature==="distribution"?"FLOW_DISTRIBUTION":feature==="sites"?"FLOW_SITES":feature==="description"?"FLOW_DESCRIPTION":"FLOW_SEARCH";
 const a=process.env[prefix+"_INPUT_USD_PER_MILLION"],b=process.env[prefix+"_OUTPUT_USD_PER_MILLION"];
 if(!a||!b||u.input===null||u.output===null)return null;
 const input=Number(a),output=Number(b);
 if(!Number.isFinite(input)||!Number.isFinite(output)||input<0||output<0||input>100000||output>100000)return null;
 return Math.ceil(u.input*input+u.output*output);
}
class ProviderError extends Error{constructor(public usage:Usage,public uncertain:boolean){super("Provider request failed");}}
function openAI(key:string):Provider{
 return {name:"openai",async generate({model,instructions,input,schema,schemaName,maxOutput,timeoutMs=25000,reasoningEffort}){
  let response:Response;try{
   response=await fetch("https://api.openai.com/v1/responses",{method:"POST",headers:{Authorization:"Bearer "+key,"Content-Type":"application/json"},cache:"no-store",signal:AbortSignal.timeout(timeoutMs),body:JSON.stringify({model,store:false,max_output_tokens:maxOutput,...(reasoningEffort?{reasoning:{effort:reasoningEffort}}:{}),instructions,input,text:{format:{type:"json_schema",name:schemaName,strict:true,schema}}})});
  }catch{throw new ProviderError({input:null,output:null},true);}
  if(!response.ok){console.warn("[Flow:engine] Request failed",response.status);throw new ProviderError({input:null,output:null},false);}
  const body=await response.json();
  const usage={input:asTokenCount(body.usage?.input_tokens),output:asTokenCount(body.usage?.output_tokens)};
  if(body.status!=="completed")throw new ProviderError(usage,false);
  const text=body.output?.flatMap((o:{content?:unknown[]})=>o.content??[]).find((c:{type:string})=>c.type==="output_text")?.text;
  if(typeof text!=="string"||text.length>120000)throw new ProviderError(usage,false);
  try{return {value:JSON.parse(text),usage};}catch{throw new ProviderError(usage,false);}
 }};
}
export async function invokeFlow<T>(args:{feature:FlowFeature;org:string;actor:string;team:string|null;listing?:string|null;instructions:string;input:object;schema:object;schemaName:string;validate:(value:unknown)=>T|null}):Promise<{ok:true;value:T}|{ok:false;message:string}>{
 const cfg=authConfig(),serviceKey=process.env.SUPABASE_FLOW_SERVICE_ROLE_KEY,key=process.env.FLOW_OPENAI_API_KEY;
 const route=professionalModelRoute(args.feature,process.env),model=route.model;
 if(!cfg||!serviceKey||!key||!model||model.length>120){console.warn("[Flow:engine] Configuration unavailable");return {ok:false,message:unavailable};}
 if(!isUuid(args.org)||!isUuid(args.actor)||args.team!==null&&!isUuid(args.team))return {ok:false,message:unavailable};
 const input=JSON.stringify(args.input);if(Buffer.byteLength(input,"utf8")>128000)return {ok:false,message:"Simplifique a solicitação e tente novamente."};
 const provider:Provider=openAI(key),service=createClient(cfg.url,serviceKey,{auth:{persistSession:false,autoRefreshToken:false}});
 const reserved=args.feature==="description"?await service.rpc("nucleo_flow_description_reserve",{p_org:args.org,p_actor:args.actor,p_listing:args.listing??null,p_provider:provider.name,p_model:model}):await service.rpc("nucleo_flow_engine_reserve",{p_org:args.org,p_actor:args.actor,p_team:args.team,p_feature:args.feature,p_provider:provider.name,p_model:model});
 if(reserved.error||!isUuid(reserved.data)){console.warn("[Flow:engine] Reservation unavailable");return {ok:false,message:unavailable};}
 const id=reserved.data;let usage:Usage={input:null,output:null},status:"completed"|"failed"|"unknown"="failed",result:T|null=null;
 try{
  const response=await provider.generate({model,instructions:args.instructions,input,schema:args.schema,schemaName:args.schemaName,maxOutput:args.feature==="distribution"?4000:1200,reasoningEffort:(args.feature==="description"||args.feature==="sites")&&model==="gpt-6-luna"?"none":undefined});
  usage=response.usage;result=args.validate(response.value);if(result!==null)status="completed";
 }catch(e){if(e instanceof ProviderError){usage=e.usage;status=e.uncertain?"unknown":"failed";}else status="unknown";}
 const settled=await service.rpc("nucleo_flow_engine_settle",{p_request:id,p_status:status,p_input:usage.input,p_output:usage.output,p_cost:pricedUsage(usage,route.priceFeature)});
 if(settled.error||settled.data!==true||result===null||status!=="completed"){
  console.warn("[Flow:engine] Request not completed",status);return {ok:false,message:unavailable};
 }
 return {ok:true,value:result};
}


// The visitor is a pseudonymous HMAC of the verified ingress address.
// No user query or raw network identifier is stored in the ledger.
export async function invokePublicSearch<T>(args:{visitor:string;instructions:string;input:object;schema:object;validate:(value:unknown)=>T|null}):Promise<T|null>{
 const cfg=authConfig(),serviceKey=process.env.SUPABASE_FLOW_SERVICE_ROLE_KEY,key=process.env.FLOW_OPENAI_API_KEY;
 const model=process.env.FLOW_SEARCH_MODEL??process.env.FLOW_OPENAI_MODEL;
 if(!cfg||!serviceKey||!key||!model||model.length>120||!/^[a-f0-9]{64}$/.test(args.visitor))return null;
 const input=JSON.stringify(args.input);if(Buffer.byteLength(input,"utf8")>20000)return null;
 const provider=openAI(key),service=createClient(cfg.url,serviceKey,{auth:{persistSession:false,autoRefreshToken:false}});
 const reserved=await service.rpc("nucleo_flow_search_reserve",{p_visitor:args.visitor,p_provider:provider.name,p_model:model});
 if(reserved.error||!isUuid(reserved.data))return null;
 const id=reserved.data;let usage:Usage={input:null,output:null},status:"completed"|"failed"|"unknown"="failed",result:T|null=null;
 try{const response=await provider.generate({model,instructions:args.instructions,input,schema:args.schema,schemaName:"nucleo_search_intent",maxOutput:700,timeoutMs:8000});usage=response.usage;result=args.validate(response.value);if(result!==null)status="completed";}
 catch(e){if(e instanceof ProviderError){usage=e.usage;status=e.uncertain?"unknown":"failed";}else status="unknown";}
 const settled=await service.rpc("nucleo_flow_engine_settle",{p_request:id,p_status:status,p_input:usage.input,p_output:usage.output,p_cost:pricedUsage(usage,"search")});
 return !settled.error&&settled.data===true&&status==="completed"?result:null;
}
