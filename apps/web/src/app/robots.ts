import type {MetadataRoute} from "next";
import {seoOrigin} from "../lib/seo";
export const dynamic="force-dynamic";
export default function robots():MetadataRoute.Robots{
 const origin=seoOrigin();
 return origin?{rules:{userAgent:"*",allow:"/",disallow:["/painel","/conta","/admin","/auth","/entrar","/cadastro","/recuperar-senha","/redefinir-senha","/demonstracao","/api/favorites","/api/search","/api/integracoes"]},sitemap:origin+"/sitemap.xml"}:{rules:{userAgent:"*",disallow:"/"}};
}
