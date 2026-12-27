import {canonical,publicPageRobots} from "../lib/seo";
import {Portal} from "./portal";
import {CreditBanner} from "./components/credit-banner";
import {publicCatalog,publicSearchRegions} from "../lib/catalog-server";
export async function generateMetadata(){const title="Núcleo | Imóveis à venda e para alugar em Curitiba",description="Encontre imóveis em Curitiba, compare ofertas e avalie seu imóvel no Núcleo.";return {title,description,robots:publicPageRobots(),alternates:{canonical:canonical("/")},openGraph:{title,description,url:canonical("/"),siteName:"Núcleo",locale:"pt_BR",type:"website" as const}};}
export const dynamic="force-dynamic";
// The home route renders its current interactive portal and server-rendered credit banner.
export default async function Home(){const [catalog,regions]=await Promise.all([publicCatalog({limit:12}),publicSearchRegions()]);return <Portal catalog={catalog} regions={regions} creditBanner={<CreditBanner/>}/>;}
