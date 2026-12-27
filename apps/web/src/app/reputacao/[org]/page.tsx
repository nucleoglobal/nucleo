import {notFound} from "next/navigation";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {reputationPage,type PublicReputation} from "../../../lib/reputation";
import {PublicReputationUI} from "../reputation-ui";
export const dynamic="force-dynamic";
export default async function Page({params,searchParams}:{params:Promise<{org:string}>;searchParams:Promise<{member?:string;page?:string}>}){
 const {org}=await params,q=await searchParams,page=reputationPage(q.page);
 if(!isUuid(org)||q.member&&!isUuid(q.member))notFound();
 const c=await authClient();if(!c)notFound();
 const [r,u]=await Promise.all([c.rpc("nucleo_reputation_public",{p_org:org,p_member:q.member||null,p_page:page}),c.auth.getUser()]);
 if(r.error||!r.data)notFound();
 return <PublicReputationUI data={r.data as PublicReputation} page={page} loggedIn={!!u.data.user?.email_confirmed_at}/>;
}
