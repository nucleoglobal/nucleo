import {Portal} from "./portal";
import {publicCatalog} from "../lib/catalog-server";
export const dynamic="force-dynamic";
export default async function Home(){return <Portal catalog={await publicCatalog({limit:12})}/>;}
