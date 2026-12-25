import {createServerClient} from "@supabase/ssr";
import {cookies} from "next/headers";
export const cookieName="nucleo-control-session";
export function config(){
 const url=process.env.NEXT_PUBLIC_SUPABASE_URL,key=process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
 if(!url||!key)return null;
 return {url,key};
}
export async function controlClient(){
 const settings=config();if(!settings)return null;
 const jar=await cookies();
 return createServerClient(settings.url,settings.key,{
  cookieOptions:{name:cookieName,httpOnly:true,sameSite:"strict",secure:process.env.CONTROL_HTTPS==="true",path:"/"},
  cookies:{getAll:()=>jar.getAll(),setAll(values){try{for(const {name,value,options} of values)jar.set(name,value,{...options,httpOnly:true,sameSite:"strict",secure:process.env.CONTROL_HTTPS==="true"});}catch{/* Proxy refreshes cookies during read-only render. */}}}
 });
}
export type ControlIdentity={role:"founder"|"reviewer"|null;aal:string};
export async function getControlIdentity(client:NonNullable<Awaited<ReturnType<typeof controlClient>>>){
 const {data:{user},error}=await client.auth.getUser();
 if(error||!user?.email_confirmed_at)return null;
 const result=await client.rpc("nucleo_control_identity");
 if(result.error||!result.data?.role)return null;
 return result.data as ControlIdentity;
}
