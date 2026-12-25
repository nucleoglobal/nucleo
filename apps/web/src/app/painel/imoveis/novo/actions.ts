"use server";
import {redirect} from "next/navigation";
import {revalidatePath} from "next/cache";
import {authClient} from "../../../../lib/auth/server";
import {categoryLabels,isUuid,parseBRL} from "../../../../lib/panel";
import {parseIntake} from "../../../../lib/intake";
type State={message:string};
export async function createProperty(_state:State,form:FormData):Promise<State>{
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const get=(key:string)=>String(form.get(key)??"").trim();
 const org=get("org"),title=get("title"),category=get("category"),purpose=get("purpose"),price=parseBRL(get("price"));
 if(!isUuid(org)||title.length<3||title.length>180||!Object.hasOwn(categoryLabels,category)||!["sale","rent"].includes(purpose)||price===null)return {message:"Confira os dados de identificação e o valor do imóvel."};
 const details=get("basic")==="yes"?null:parseIntake(form);
 if(!details&&get("basic")!=="yes")return {message:"Confira o endereço, CEP, características e valores. Os campos obrigatórios precisam ser preenchidos."};
 const result=await client.rpc("nucleo_create_complete_intake",{p_org:org,p_category:category,p_purpose:purpose,p_title:title,p_price_cents:price,p_details:details});
 if(result.error||!isUuid(result.data))return {message:"Não foi possível salvar. Confira os dados e sua permissão de cadastro e edição."};
 revalidatePath("/painel");
 redirect("/painel/imoveis/"+result.data+(details?"#fotos":""));
}
