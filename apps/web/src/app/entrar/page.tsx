import {authReturnTarget,authCallbackNotice} from "../../lib/auth/config";
import {AuthShell} from "../auth/auth-shell";
import {AuthForm} from "../auth/auth-form";
import {authConfig} from "../../lib/auth/config";
export default async function Page({searchParams}:{searchParams:Promise<{confirmacao?:string;next?:string;senha?:string}>}) {
  const query=await searchParams;
  return <AuthShell title="Seu espaço, suas possibilidades." description="Acesse o Núcleo e continue de onde parou."><AuthForm next={authReturnTarget(query.next)} mode="login" configured={!!authConfig()} confirmationNotice={authCallbackNotice(query.confirmacao)} passwordChanged={query.senha==="alterada"}/></AuthShell>;
}
