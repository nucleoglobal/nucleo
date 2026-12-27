"use client";
import {useEffect,useState,type ReactNode} from "react";
export function AuthShell({children,title,description,professional=false}:{children:ReactNode;title:string;description:string;professional?:boolean}) {
  const [theme,setTheme]=useState<"dark"|"light">(professional?"dark":"light");
  useEffect(()=>{const stored=localStorage.getItem(professional?"nucleo-theme":"nucleo-portal-theme");if(stored==="light"||stored==="dark")setTheme(stored);},[professional]);
  return <main className={"portal auth-page"+(professional?"":" public-portal")} data-theme={theme}>
    <header className="topbar"><a className="brand" href="/" aria-label="Núcleo, início">núcleo<span className="brand-dot">.</span></a><a className="auth-back" href="/">Voltar ao portal ↗</a></header>
    <section className="auth-layout">
      <div className="auth-aside"><div className="auth-orbit" aria-hidden="true"><i/><i/><i/><span/></div><p className="section-kicker">NÚCLEO</p><h1>{title}</h1><p>{description}</p></div>
      <div className="auth-panel">{children}</div>
    </section>
    <footer className="site-footer"><span>núcleo.</span><span>© 2026 Núcleo</span></footer>
  </main>;
}
