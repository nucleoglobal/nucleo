import {redirect} from "next/navigation";
import {controlClient,getControlIdentity} from "../../lib/auth";
import {AuthShell,MfaForm} from "../auth-ui";
import {logout} from "../actions";
export const dynamic="force-dynamic";
export default async function Page(){
 const client=await controlClient();if(!client)redirect("/entrar");
 const identity=await getControlIdentity(client);if(!identity)redirect("/entrar");
 if(identity.aal==="aal2")redirect("/dashboard");
 const result=await client.auth.mfa.listFactors();
 return <AuthShell>{result.error?<><h2>Autenticador indisponível</h2><p className="muted">Não foi possível consultar os fatores de autenticação.</p><form action={logout}><button className="secondary">Sair</button></form></>:<MfaForm factors={result.data.totp.filter(f=>f.status==="verified").map(f=>({id:f.id,name:f.friendly_name??"Autenticador"}))}/>}</AuthShell>;
}
