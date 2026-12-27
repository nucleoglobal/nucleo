import {NextResponse} from "next/server";
import {compareCatalog} from "../../../lib/catalog-server";
import {parseRefs} from "../../../lib/comparison";
import {validSiteSlug} from "../../../lib/agency-sites";
export const dynamic="force-dynamic";
export async function GET(req:Request){
 const p=new URL(req.url).searchParams,raw=p.get("refs")??"",slug=p.get("slug");
 if(raw.length>2500||slug!==null&&!validSiteSlug(slug))return NextResponse.json({error:"Seleção inválida"},{status:400});
 const refs=parseRefs(raw);if(!refs.length||refs.length>24)return NextResponse.json({error:"Seleção inválida"},{status:400});
 const data=await compareCatalog(refs,slug);
 return NextResponse.json(data??{error:"Não foi possível atualizar a seleção"},{status:data?200:503,headers:{"Cache-Control":"no-store"}});
}
