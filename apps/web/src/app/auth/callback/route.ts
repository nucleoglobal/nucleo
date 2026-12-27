import {NextRequest,NextResponse} from "next/server";
import {authClient} from "../../../lib/auth/server";
import {platformOrigin,authDestination,authCallbackFallback} from "../../../lib/auth/config";
import {recoveryCookie,recoveryLifetime,recoveryProof} from "../../../lib/auth/recovery";
export async function GET(request:NextRequest) {
 const origin=platformOrigin();
 const headers={"Cache-Control":"private, no-store","Referrer-Policy":"no-referrer"};
 if(!origin)return new NextResponse("Não foi possível concluir a autenticação.",{status:503,headers});
 const code=request.nextUrl.searchParams.get("code"),flowId=request.nextUrl.searchParams.get("sb_flow_id"),next=request.nextUrl.searchParams.get("next");
 const client=await authClient();
 if(code&&client&&code.length<=512&&(!flowId||flowId.length<=256)){
  const {data,error}=await client.auth.exchangeCodeForSession(code,flowId?{flowId}:undefined);
  if(!error&&data.session){
   if("redirectType" in data&&data.redirectType==="recovery"){
    const proof=recoveryProof(data.session.access_token);
    if(!proof){await client.auth.signOut({scope:"local"});return NextResponse.redirect(origin+authCallbackFallback(undefined,true),{headers});}
    const response=NextResponse.redirect(origin+"/redefinir-senha",{headers});
    response.cookies.set(recoveryCookie,proof,{httpOnly:true,sameSite:"lax",secure:origin.startsWith("https:"),path:"/redefinir-senha",maxAge:recoveryLifetime});
    return response;
   }
   if(next!=="redefinir")return NextResponse.redirect(origin+authDestination(next),{headers});
  }
 }
 return NextResponse.redirect(origin+authCallbackFallback(next),{headers});
}
