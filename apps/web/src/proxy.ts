import {createServerClient} from "@supabase/ssr";
import {NextResponse, type NextRequest} from "next/server";
import {authConfig} from "./lib/auth/config";
export async function proxy(request: NextRequest) {
  const config = authConfig();
  let response = NextResponse.next({request});
  response.headers.set("Cache-Control", "private, no-store");
  if (!config) return response;
  const client = createServerClient(config.url,config.key,{
    cookies:{
      getAll:()=>request.cookies.getAll(),
      setAll(values,headers) {
        for (const {name,value} of values) request.cookies.set(name,value);
        response=NextResponse.next({request});
        for(const {name,value,options} of values) response.cookies.set(name,value,{...options,httpOnly:true});
        for(const [name,value] of Object.entries(headers)) response.headers.set(name,value);
        response.headers.set("Cache-Control","private, no-store");
      },
    },
  });
  await client.auth.getUser();
  return response;
}
export const config = {matcher:["/conta/:path*","/painel/:path*","/admin/:path*","/entrar","/cadastro"]};
