import {redirect} from "next/navigation";
import {config,controlClient,getControlIdentity} from "../../lib/auth";
import {AuthShell,LoginForm} from "../auth-ui";
export const dynamic="force-dynamic";
export default async function Page(){
 const client=await controlClient();if(client){const identity=await getControlIdentity(client);if(identity)redirect(identity.aal==="aal2"?"/dashboard":"/mfa");}
 return <AuthShell><LoginForm configured={!!config()}/></AuthShell>;
}
