import {AuthShell} from "../auth/auth-shell";
import {AuthForm} from "../auth/auth-form";
import {authConfig} from "../../lib/auth/config";
export default async function Page({searchParams}:{searchParams:Promise<{confirmacao?:string}>}) {
  const query=await searchParams;
  return <AuthShell title="Seu espaço, suas possibilidades." description="Acesse o Núcleo e continue de onde parou."><AuthForm mode="login" configured={!!authConfig()} confirmationError={query.confirmacao==="erro"}/></AuthShell>;
}
