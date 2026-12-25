"use client";
import {useEffect,useState,type ReactNode} from "react";
export function AuthShell({children,title,description}:{children:ReactNode;title:string;description:string}) {
  const [theme,setTheme]=useState<"dark"|"light">("dark");
  useEffect(()=>{const stored=localStorage.getItem("nucleo-theme");if(stored==="light"||stored==="dark")setTheme(stored);},[]);
  return <main className="portal auth-page" data-theme={theme}>
    <header className="topbar"><a className="brand" href="/" aria-label="Núcleo, início"><span className="brand-mark" aria-hidden="true"><i/><i/><i/></span>núcleo<span className="brand-dot">.</span></a><a className="auth-back" href="/">Voltar ao portal ↗</a></header>
    <section className="auth-layout">
      <div className="auth-aside"><div className="auth-orbit" aria-hidden="true"><i/><i/><i/><span/></div><p className="section-kicker">NÚCLEO</p><h1>{title}</h1><p>{description}</p></div>
      <div className="auth-panel">{children}</div>
    </section>
    <footer className="site-footer"><span>núcleo.</span><span>Ambiente local de desenvolvimento</span></footer>
  </main>;
}
