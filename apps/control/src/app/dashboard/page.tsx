import {redirect} from "next/navigation";
import {controlClient,getControlIdentity} from "../../lib/auth";
import {DashboardUI,type Overview,type ReviewData,type FlaggedOffer} from "./dashboard-ui";
import {AuthShell} from "../auth-ui";
import {logout} from "../actions";
export const dynamic="force-dynamic";
export default async function Page(){
 const client=await controlClient();if(!client)redirect("/entrar");
 const identity=await getControlIdentity(client);if(!identity)redirect("/entrar");
 if(identity.aal!=="aal2")redirect("/mfa");
 const reviews=await client.rpc("nucleo_review_dashboard");
 const flagged=await client.rpc("nucleo_control_flagged_offers");
 const overview=identity.role==="founder"?await client.rpc("nucleo_control_overview"):null;
 if(reviews.error||flagged.error||overview?.error||!identity.role)return <AuthShell><h2>Dados indisponíveis</h2><p className="muted">Não foi possível consultar o Control. Confira a autorização e o banco local.</p><form action={logout}><button className="secondary">Sair</button></form></AuthShell>;
 return <DashboardUI role={identity.role} overview={overview?.data as Overview??null} reviews={reviews.data as ReviewData} flagged={flagged.data as FlaggedOffer[]}/>;
}
