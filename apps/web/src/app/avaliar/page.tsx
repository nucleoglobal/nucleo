import {authClient} from "../../lib/auth/server";
import {ValuationUI} from "./valuation-ui";
import type {Valuation} from "../../lib/valuation";
export const dynamic="force-dynamic";
export default async function Page(){
 const client=await authClient();const user=client?(await client.auth.getUser()).data.user:null;
 if(!client||!user?.email_confirmed_at)return <ValuationUI org={null} history={[]} loggedIn={false}/>;
 const profile=await client.rpc("nucleo_my_registration");
 if(!profile.data)return <main className="portal public-portal valuation-page"><section className="valuation-form-card"><h1>Complete seu perfil</h1><p>Confirme seus dados na conta antes de solicitar a avaliação.</p><a className="panel-primary" href="/conta?next=avaliar">Completar cadastro</a></section></main>;
 const r=await client.rpc("nucleo_valuation_history",{p_org:null});
 return <ValuationUI org={null} history={r.error?[]:(r.data as Valuation[]).map(v=>({...v,report:v.delivered_at?v.report:null}))}/>;
}
