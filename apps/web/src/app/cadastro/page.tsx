import {authReturnTarget} from "../../lib/auth/config";
import {AuthShell} from "../auth/auth-shell";
import {AuthForm} from "../auth/auth-form";
import {authConfig,platformOrigin} from "../../lib/auth/config";
export const dynamic="force-dynamic";
export default async function Page({searchParams}:{searchParams:Promise<{next?:string}>}) {
 const query=await searchParams;
  return <AuthShell title="O mercado imobiliário mais conectado." description="Escolha como deseja fazer parte do Núcleo."><AuthForm next={authReturnTarget(query.next)} mode="signup" configured={!!authConfig()&&!!platformOrigin()} localMail={process.env.NODE_ENV!=="production"}/></AuthShell>;
}
