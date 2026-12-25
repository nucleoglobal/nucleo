import {redirect,notFound} from "next/navigation";
import {authClient} from "../../../../lib/auth/server";
import {isUuid} from "../../../../lib/panel";
import {photoSlots,photoBucket,maxPhotosPerListing,type Intake} from "../../../../lib/intake";
import {IntakeUI} from "./intake-ui";
export const dynamic="force-dynamic";
export default async function Page({params}:{params:Promise<{id:string}>}){
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const {id}=await params;if(!isUuid(id))notFound();
 const result=await client.rpc("nucleo_listing_intake",{p_listing:id});
 if(result.error||!result.data)notFound();
 const photos=await client.storage.from(photoBucket).list(id.toLowerCase(),{limit:maxPhotosPerListing,sortBy:{column:"name",order:"asc"}});
 return <IntakeUI data={result.data as Intake} slots={(photos.data??[]).map(p=>p.name).filter(p=>photoSlots.includes(p))} photoError={!!photos.error}/>;
}
