import {createServerClient} from "@supabase/ssr";
import {NextResponse, type NextRequest} from "next/server";
import {createClient} from "@supabase/supabase-js";
import {validDomain,domainHostname} from "./lib/site-domains";
import {authConfig} from "./lib/auth/config";
export async function proxy(request: NextRequest) {
  const config = authConfig();
  if(process.env.NUCLEO_CUSTOM_DOMAINS_ENABLED==="true"){
    const host=domainHostname((request.headers.get("host")??"").split(":")[0]);
    const platform=(process.env.NUCLEO_PLATFORM_HOSTS??"").split(",").map(domainHostname).filter(Boolean);
    if(!platform.length)return new NextResponse("Host configuration unavailable",{status:503});
    if(!platform.includes(host)){
      if(!validDomain(host)||!config||request.method!=="GET"&&request.method!=="HEAD"&&!(request.method==="POST"&&request.nextUrl.pathname==="/api/search/interpret"))return new NextResponse("Not found",{status:404});
      const client=createClient(config.url,config.key,{auth:{persistSession:false,autoRefreshToken:false},global:{fetch:(input,init)=>fetch(input,{...init,cache:"no-store"})}});
      const r=await client.rpc("nucleo_site_domain_resolve",{p_host:host});
      if(r.error||!r.data?.slug)return new NextResponse("Site não disponível",{status:404});
      const path=request.nextUrl.pathname,sitePath="/s/"+r.data.slug;
      if(path==="/"||path===sitePath){
        const url=request.nextUrl.clone();url.pathname=sitePath;
        const headers=new Headers(request.headers);headers.set("x-nucleo-custom-domain",host);
        const result=NextResponse.rewrite(url,{request:{headers}});result.headers.set("Cache-Control","private, no-store");return result;
      }
      if(path==="/api/search/interpret"&&request.method==="POST"){const url=request.nextUrl.clone();url.searchParams.set("slug",r.data.slug);return NextResponse.rewrite(url);}
      if(path==="/api/favorites"){const url=request.nextUrl.clone();url.searchParams.set("slug",r.data.slug);return NextResponse.rewrite(url);}
      if(/^\/api\/(public-photo|site-cover|site-logo)\/[0-9a-f-]{36}$/.test(path))return NextResponse.next();
      return new NextResponse("Not found",{status:404});
    }
  }
  // Cookie refresh remains confined to professional/account routes.
  if(!/^\/(conta|painel|avaliar|reputacao)(\/|$)|^\/(entrar|cadastro|recuperar-senha|redefinir-senha)$/.test(request.nextUrl.pathname))return NextResponse.next();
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
export const config = {matcher:["/((?!_next/static|_next/image|favicon.ico|demo-sites/).*)"]};
