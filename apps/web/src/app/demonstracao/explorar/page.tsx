import {notFound} from "next/navigation";
import {demosEnabled} from "../../../lib/public-release";
import {Explore} from "../../explorar/explore";
export default function Page(){if(!demosEnabled())notFound();return <Explore/>;}
