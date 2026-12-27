import {AuthShell} from "../auth/auth-shell";
import {RecoveryForm} from "../auth/recovery-form";
import {authClient} from "../../lib/auth/server";
import {cookies} from "next/headers";
import {recoveryCookie,validRecoveryProof} from "../../lib/auth/recovery";
import {redirect} from "next/navigation";
export const dynamic="force-dynamic";
export default async function Page(){const client=await authClient();const r=await client?.auth.getUser();if(!r?.data.user?.email_confirmed_at)redirect("/recuperar-senha");const session=(await client!.auth.getSession()).data.session;if(!validRecoveryProof((await cookies()).get(recoveryCookie)?.value,session?.access_token))redirect("/recuperar-senha");return <AuthShell title="Proteja sua conta." description="Escolha uma senha forte e exclusiva."><RecoveryForm reset/></AuthShell>;}
