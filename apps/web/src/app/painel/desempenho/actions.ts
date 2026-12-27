"use server";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {goalMetrics,validMonth} from "../../../lib/performance";
import {revalidatePath} from "next/cache";
export async function setPerformanceGoal(_state:{ok:boolean;message:string},form:FormData){
 const get=(k:string)=>String(form.get(k)??"").trim();
 const org=get("org"),month=get("month"),kind=get("kind"),id=get("id"),metric=get("metric"),raw=get("target");
 const target=raw===""?null:Number(raw);
 if(!isUuid(org)||!isUuid(id)||!validMonth(month)||!["organization","team","member"].includes(kind)||!Object.hasOwn(goalMetrics,metric)||(target!==null&&(!/^\d{1,7}$/.test(raw)||!Number.isInteger(target)||target<1||target>1000000)))return {ok:false,message:"Confira o mês, o indicador e a meta (número inteiro positivo)."};
 const client=await authClient();if(!client)return {ok:false,message:"Acesso indisponível."};
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)return {ok:false,message:"Acesso indisponível."};
 const r=await client.rpc("nucleo_performance_set_goal",{p_org:org,p_month:month+"-01",p_kind:kind,p_id:id,p_metric:metric,p_target:target});
 if(r.error)return {ok:false,message:"Não foi possível salvar. Confira suas permissões e o escopo selecionado."};
 revalidatePath("/painel");
 return {ok:true,message:target===null?"Meta removida.":"Meta atualizada."};
}
