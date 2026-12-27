"use server";
import {authClient} from "../../lib/auth/server";
import {parseBrazilianDecimal} from "../../lib/number-format";
export async function submitCredit(_state:{ok:boolean;message:string},form:FormData){
 const get=(key:string)=>String(form.get(key)??"").trim();
 const kind=get("kind"),phone=get("phone").replace(/\D/g,""),city=get("city"),goal=kind==="financing"?"Compra de imóvel":get("goal");
 const value=parseBrazilianDecimal(get("property")),amount=parseBrazilianDecimal(get("amount"));
 if(!["financing","equity"].includes(kind)||!/^[0-9]{10,11}$/.test(phone)||city.length<2||city.length>120||goal.length<2||goal.length>120||value===null||amount===null||get("consent")!=="on")return {ok:false,message:"Confira os dados e autorize o contato."};
 const property=Math.round(value*100),requested=kind==="financing"?property-Math.round(amount*100):Math.round(amount*100);
 if(!Number.isSafeInteger(property)||!Number.isSafeInteger(requested)||property<=0||property>100000000000||requested<=0||requested>property)return {ok:false,message:"Confira o valor do imóvel e o valor pretendido."};
 const c=await authClient();if(!c)return {ok:false,message:"Entre na sua conta."};
 const {data:{user}}=await c.auth.getUser();if(!user?.email_confirmed_at)return {ok:false,message:"Confirme seu e-mail antes de continuar."};
 const r=await c.rpc("nucleo_credit_request",{p_kind:kind,p_phone:phone,p_city:city,p_property_cents:property,p_requested_cents:requested,p_goal:goal,p_consent:true});
 if(r.error?.code==="23505")return {ok:false,message:"Você já tem uma solicitação dessa modalidade em andamento."};
 if(r.error)return {ok:false,message:"Não foi possível registrar sua solicitação. Tente novamente."};
 return {ok:true,message:"Solicitação recebida. Nossa equipe poderá entrar em contato para dar continuidade à análise."};
}
