import {notFound} from "next/navigation";
import {demosEnabled} from "../../lib/public-release";
import {Portal} from "../portal";
export default function Page(){if(!demosEnabled())notFound();return <Portal/>;}
