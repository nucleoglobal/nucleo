"use server";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {revalidatePath} from "next/cache";
async function clientFor(org:string){
 if(!isUuid(org))return null;
 const client=await authClient();if(!client)return null;
 const {data:{user},error}=await client.auth.getUser();
 return !error&&user?.email_confirmed_at?client:null;
}
export async function saveTeam(org:string,team:string|null,name:string,manager:string|null){
 const client=await clientFor(org);if(!client||(team!==null&&!isUuid(team))||(manager!==null&&!isUuid(manager))||typeof name!=="string"||name.trim().length<2||name.trim().length>100)return {ok:false,message:"Confira o nome e o gerente."};
 const r=await client.rpc("nucleo_structure_team",{p_org:org,p_team:team,p_name:name.trim(),p_manager:manager});
 if(r.error)return {ok:false,message:"Não foi possível salvar. Confira o nome da equipe e suas permissões."};
 revalidatePath("/painel");return {ok:true,message:team?"Equipe atualizada.":"Equipe criada."};
}
export async function moveAgent(org:string,member:string,team:string|null,expected:string|null){
 const client=await clientFor(org);if(!client||!isUuid(member)||(team!==null&&!isUuid(team))||(expected!==null&&!isUuid(expected)))return {ok:false,message:"Selecione um corretor e uma equipe válidos."};
 const r=await client.rpc("nucleo_structure_move",{p_org:org,p_member:member,p_team:team,p_expected:expected});
 if(r.error)return {ok:false,message:"Não foi possível transferir. Atualize a estrutura e confira as permissões."};
 revalidatePath("/painel");return {ok:true,message:"Corretor movimentado. Leads anteriores não foram alterados."};
}
