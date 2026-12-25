import {NextRequest,NextResponse} from "next/server";
import {authClient} from "../../../lib/auth/server";
import {localOrigin} from "../../../lib/auth/config";
export async function GET(request:NextRequest) {
  const code=request.nextUrl.searchParams.get("code");
  const client=await authClient();
  if(code&&client) {
    const {error}=await client.auth.exchangeCodeForSession(code);
    if(!error) return NextResponse.redirect(localOrigin+"/conta",{headers:{"Cache-Control":"private, no-store","Referrer-Policy":"no-referrer"}});
  }
  return NextResponse.redirect(localOrigin+"/entrar?confirmacao=erro",{headers:{"Cache-Control":"private, no-store","Referrer-Policy":"no-referrer"}});
}
