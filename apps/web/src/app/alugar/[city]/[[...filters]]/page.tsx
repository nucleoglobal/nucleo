import {LandingPage,landingMetadata,type LandingProps} from "../../../seo-components/landing-page";
export const dynamic="force-dynamic";
export function generateMetadata(props:LandingProps){return landingMetadata("rent",props);}
export default function Page(props:LandingProps){return <LandingPage purpose="rent" props={props}/>;}
