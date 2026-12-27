import {AuthShell} from "../auth/auth-shell";
import {RecoveryForm} from "../auth/recovery-form";
export default function Page(){return <AuthShell title="Volte para o Núcleo." description="Enviaremos um link de recuperação para o seu e-mail."><RecoveryForm localMail={process.env.NODE_ENV!=="production"}/></AuthShell>;}
