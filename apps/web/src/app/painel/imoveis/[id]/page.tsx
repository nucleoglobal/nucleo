import {redirect,notFound} from "next/navigation";
import {authClient} from "../../../../lib/auth/server";
import {PortfolioUI} from "./portfolio-ui";
import {isUuid,type PortfolioDetail,type SharedListingDetail} from "../../../../lib/panel";
import {photoSlots,photoBucket,maxPhotosPerListing,type Intake} from "../../../../lib/intake";
import {SharedListingUI} from "./shared-listing-ui";
import {getDescriptionBalance} from "../description-actions";
import {IntakeUI} from "./intake-ui";
import {type Release} from "../../../../lib/verification";
import {ListingChannelUI} from "../../integracoes/listing-channels";
import type {ListingChannels} from "../../../../lib/integrations";
import {ReleaseUI} from "../../verificacao/verification-ui";
export const dynamic="force-dynamic";
export default async function Page({params}:{params:Promise<{id:string}>}){
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const {id}=await params;if(!isUuid(id))notFound();
 const result=await client.rpc("nucleo_listing_intake",{p_listing:id});
 if(result.error||!result.data){
  const shared=await client.rpc("nucleo_shared_listing_detail",{p_listing:id});
  if(shared.error||!shared.data)notFound();
  return <SharedListingUI data={shared.data as SharedListingDetail}/>;
 }
 const photos=await client.storage.from(photoBucket).list(id.toLowerCase(),{limit:maxPhotosPerListing,sortBy:{column:"name",order:"asc"}});
 const order=await client.rpc("nucleo_photo_order",{p_listing:id});
 const slots=(photos.data??[]).map(p=>p.name).filter(p=>photoSlots.includes(p));
 const ordered=Array.isArray(order.data)?order.data.filter((slot:string)=>slots.includes(slot)):[];
 const sorted=[...ordered,...slots.filter(slot=>!ordered.includes(slot))];
 const release=await client.rpc("nucleo_release_status",{p_listing:id});
 const management=await client.rpc("nucleo_portfolio_detail",{p_listing:id});
 const channels=await client.rpc("nucleo_integration_listing_channels",{p_listing:id});
 const channelData=channels.error?null:channels.data as ListingChannels;
 const releaseData=release.data as Release|null;
 const integratedPublish=!!channelData?.channels.length&&!!releaseData?.allowed&&releaseData.verified&&releaseData.complete&&!["ready","pending_internal","moderated","inactive"].includes(releaseData.state);
 return <IntakeUI balance={result.data.can_edit?await getDescriptionBalance(result.data.organization_id,id):null} ownerAccess={!!management.data?.owner} termAccess={!!management.data?.terms} managementPanel={management.error?<p className="panel-help">Gestão indisponível. Confira a migração do banco.</p>:<PortfolioUI key={management.data.revision} id={id} purpose={result.data.purpose} data={management.data as PortfolioDetail}/>} releasePanel={release.error?<p className="panel-help">Não foi possível consultar a liberação.</p>:<ReleaseUI id={id} org={result.data.organization_id} data={release.data as Release} integratedPublish={integratedPublish} channels={<ListingChannelUI id={id} data={channelData} publishLabel={integratedPublish?(releaseData!.mode==="required"?"Solicitar aprovação interna":"Publicar no portal Núcleo"):undefined}/>}/>} data={result.data as Intake} slots={sorted} photoError={!!photos.error}/>;
}
