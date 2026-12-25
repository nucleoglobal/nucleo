import {redirect,notFound} from "next/navigation";
import {authClient} from "../../../../lib/auth/server";
import {PortfolioUI} from "./portfolio-ui";
import {isUuid,type PortfolioDetail} from "../../../../lib/panel";
import {photoSlots,photoBucket,maxPhotosPerListing,type Intake} from "../../../../lib/intake";
import {IntakeUI} from "./intake-ui";
import {type Release} from "../../../../lib/verification";
import {ReleaseUI} from "../../verificacao/verification-ui";
export const dynamic="force-dynamic";
export default async function Page({params}:{params:Promise<{id:string}>}){
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const {id}=await params;if(!isUuid(id))notFound();
 const result=await client.rpc("nucleo_listing_intake",{p_listing:id});
 if(result.error||!result.data)notFound();
 const photos=await client.storage.from(photoBucket).list(id.toLowerCase(),{limit:maxPhotosPerListing,sortBy:{column:"name",order:"asc"}});
 const order=await client.rpc("nucleo_photo_order",{p_listing:id});
 const slots=(photos.data??[]).map(p=>p.name).filter(p=>photoSlots.includes(p));
 const ordered=Array.isArray(order.data)?order.data.filter((slot:string)=>slots.includes(slot)):[];
 const sorted=[...ordered,...slots.filter(slot=>!ordered.includes(slot))];
 const release=await client.rpc("nucleo_release_status",{p_listing:id});
 const management=await client.rpc("nucleo_portfolio_detail",{p_listing:id});
 return <IntakeUI ownerAccess={!!management.data?.owner} termAccess={!!management.data?.terms} managementPanel={management.error?<p className="panel-help">Gestão indisponível. Confira a migração do banco.</p>:<PortfolioUI key={management.data.revision} id={id} purpose={result.data.purpose} data={management.data as PortfolioDetail}/>} releasePanel={release.error?<p className="panel-help">Não foi possível consultar a liberação.</p>:<ReleaseUI id={id} org={result.data.organization_id} data={release.data as Release}/>} data={result.data as Intake} slots={sorted} photoError={!!photos.error}/>;
}
