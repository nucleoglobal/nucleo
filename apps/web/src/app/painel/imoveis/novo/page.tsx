import {redirect,notFound} from "next/navigation";
import {authClient} from "../../../../lib/auth/server";
import {isUuid,type Snapshot} from "../../../../lib/panel";
import {CreatePropertyUI} from "./create-ui";
export const dynamic="force-dynamic";
export default async function Page({searchParams}:{searchParams:Promise<{org?:string}>}){
 const client=await authClient();if(!client)redirect("/entrar");
 const {data:{user},error}=await client.auth.getUser();if(error||!user?.email_confirmed_at)redirect("/entrar");
 const {org}=await searchParams;if(!isUuid(org))notFound();
 const result=await client.rpc("nucleo_panel_snapshot",{p_org:org});
 if(result.error||!result.data||!(result.data as Snapshot).canCreate)notFound();
 return <CreatePropertyUI org={org} name={(result.data as Snapshot).org.name}/>;
}
