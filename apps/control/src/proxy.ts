import {createServerClient} from "@supabase/ssr";
import {NextResponse,type NextRequest} from "next/server";
export async function proxy(request:NextRequest){
 const url=process.env.NEXT_PUBLIC_SUPABASE_URL,key=process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
 let response=NextResponse.next({request});
 response.headers.set("Cache-Control","private, no-store");
 if(!url||!key)return response;
 const client=createServerClient(url,key,{
  cookieOptions:{name:"nucleo-control-session",httpOnly:true,sameSite:"strict",secure:process.env.CONTROL_HTTPS==="true",path:"/"},
  cookies:{getAll:()=>request.cookies.getAll(),setAll(values,headers){
   for(const {name,value} of values)request.cookies.set(name,value);
   response=NextResponse.next({request});
   for(const {name,value,options} of values)response.cookies.set(name,value,{...options,httpOnly:true,sameSite:"strict",secure:process.env.CONTROL_HTTPS==="true"});
   for(const [name,value] of Object.entries(headers))response.headers.set(name,value);
   response.headers.set("Cache-Control","private, no-store");
  }}
 });
 await client.auth.getUser();
 return response;
}
export const config={matcher:["/entrar","/mfa","/dashboard/:path*","/avaliacoes/:path*"]};
