import {AuthShell} from "../auth/auth-shell";
import {AuthForm} from "../auth/auth-form";
import {authConfig} from "../../lib/auth/config";
export const dynamic="force-dynamic";
export default function Page() {
  return <AuthShell title="O mercado imobiliário mais conectado." description="Escolha como deseja fazer parte do Núcleo."><AuthForm mode="signup" configured={!!authConfig()}/></AuthShell>;
}
