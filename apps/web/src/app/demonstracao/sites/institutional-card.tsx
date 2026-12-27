"use client";
import {useState,type CSSProperties} from "react";
import {institutionalAddress,institutionalPhoneHref,type SiteInstitutional} from "../../../lib/site-institutional";
import {BrandLogo} from "./brand-logo";
import styles from "./institutional.module.css";

// Layout essentials are attached to the HTML so an older development
// stylesheet cannot turn the institutional block into unformatted text.
const cardLayout:CSSProperties={
 width:"calc(100% - var(--site-gutter, 24px) - var(--site-gutter, 24px))",
 maxWidth:"var(--site-content, 1510px)",margin:"56px auto 64px",boxSizing:"border-box",
 display:"flex",flexWrap:"wrap",alignItems:"center",gap:"clamp(20px, 3.5vw, 50px)",
 color:"var(--site-ink, #172721)",overflowWrap:"break-word",
};
const visualLayout:CSSProperties={
 flex:"1 1 350px",minWidth:0,position:"relative",aspectRatio:"1.55 / 1",isolation:"isolate",display:"block",padding:0,border:0,background:"transparent",cursor:"pointer",
};
const backLayout:CSSProperties={
 position:"absolute",inset:"10% 13% 15% 5%",borderRadius:"clamp(15px, 2vw, 25px)",
 backgroundColor:"var(--site-accent, #24594b)",
 backgroundImage:"linear-gradient(145deg,rgba(0,0,0,.07) 0%,rgba(0,0,0,.35) 50%,rgba(0,0,0,.57) 100%)",
 transform:"rotate(-7deg)",boxShadow:"0 20px 36px rgba(0,0,0,.15)",overflow:"hidden",
};
const frontLayout:CSSProperties={
 position:"absolute",inset:"19% 4% 7% 13%",display:"flex",alignItems:"center",justifyContent:"center",
 padding:"7%",boxSizing:"border-box",borderRadius:"clamp(15px, 2vw, 25px)",
 backgroundColor:"#f0f1ef",backgroundImage:"linear-gradient(122deg,#d7dad9 0%,#f8f9f8 36%,#e8eae9 70%,#cfd4d2 100%)",
 border:"1px solid rgba(255,255,255,.8)",boxShadow:"0 22px 44px rgba(0,0,0,.24), inset 0 1px 1px rgba(255,255,255,.9)",
 color:"#192521",overflow:"hidden",
};
const infoLayout:CSSProperties={
 flex:"1 1 340px",minWidth:0,display:"flex",flexDirection:"column",alignItems:"flex-start",
 gap:18,padding:"clamp(24px, 3.5vw, 46px)",boxSizing:"border-box",
 borderRadius:"var(--site-radius, 24px)",background:"var(--site-panel, #fff)",
 border:"1px solid var(--site-line, #d6dedb)",overflowWrap:"anywhere",
};
const contactLayout:CSSProperties={display:"flex",flexDirection:"column",alignItems:"flex-start",gap:10,fontSize:14,lineHeight:1.5,overflowWrap:"anywhere",minWidth:0,width:"100%"};
const linkStyle:CSSProperties={color:"var(--site-ink, #172721)",textDecoration:"none",maxWidth:"100%",overflowWrap:"anywhere"};
export function InstitutionalCard({data,brand,logoId}:{data:SiteInstitutional;brand:string;logoId?:string|null}){
 const [open,setOpen]=useState(false);
 if(!Object.values(data).some(v=>v.trim()))return null;
 const name=data.name.trim()||brand,address=institutionalAddress(data),phone=institutionalPhoneHref(data.phone),whatsapp=institutionalPhoneHref(data.whatsapp,true);
 return <section id="demo-about" className={styles.card} style={cardLayout} aria-label="Informações da imobiliária">
  <button type="button" className={styles.visual} style={visualLayout} aria-label="Abrir ou fechar cartões da imobiliária" aria-pressed={open} onPointerEnter={e=>{if(e.pointerType==="mouse")setOpen(true);}} onPointerLeave={e=>{if(e.pointerType==="mouse")setOpen(false);}} onPointerUp={e=>{if(e.pointerType!=="mouse")setOpen(v=>!v);}} onClick={e=>{if(e.detail===0)setOpen(v=>!v);}}>
   <span className={styles.back} aria-hidden="true" style={{...backLayout,transform:open?"translateX(-4%) rotate(-7deg)":"rotate(-7deg)"}}>
    <span style={{position:"absolute",inset:"12% 7%",border:"1px solid rgba(255,255,255,.32)",borderRadius:14}}/>
    <span style={{position:"absolute",top:"-45%",right:"-18%",width:"95%",height:"170%",border:"1px solid rgba(255,255,255,.22)",borderRadius:"50%"}}/>
   </span>
   <span className={styles.front} aria-hidden="true" style={{...frontLayout,transform:open?"translateX(4%)":"none"}}>
    <span style={{position:"absolute",top:"10%",left:"7%",width:"12%",height:3,borderRadius:4,background:"var(--site-accent, #24594b)"}}/>
    {logoId?<BrandLogo key={logoId} src={"/api/site-logo/"+logoId} alt="" style={{display:"block",width:"100%",height:"100%",maxWidth:"min(82%, 330px)",maxHeight:"72%",objectFit:"contain",position:"relative"}}/>:<strong style={{maxWidth:"100%",fontSize:"clamp(20px, 3.2vw, 45px)",lineHeight:1.1,letterSpacing:"-.045em",fontWeight:650,textAlign:"center",overflowWrap:"anywhere"}}>{brand}</strong>}
    <span style={{position:"absolute",right:"7%",bottom:"9%",width:"25%",height:1,background:"linear-gradient(90deg,transparent,var(--site-accent, #24594b))"}}/>
   </span>
  </button>
  <div style={infoLayout}>
   <div style={{width:"100%",minWidth:0}}>
    <h2 style={{fontSize:"clamp(28px, 3vw, 42px)",lineHeight:1.12,fontWeight:650,margin:"0 0 13px",letterSpacing:"-.045em"}}>{name}</h2>
    {address&&<address style={{fontStyle:"normal",lineHeight:1.65,fontSize:15,color:"var(--site-muted, #53635d)"}}>{address}</address>}
    {(data.creci||data.cnpj)&&<div style={{display:"flex",flexWrap:"wrap",gap:"7px 20px",marginTop:13,fontSize:12,color:"var(--site-muted, #53635d)"}}>{data.creci&&<span>CRECI {data.creci}</span>}{data.cnpj&&<span>CNPJ {data.cnpj}</span>}</div>}
   </div>
   {(phone||whatsapp||data.email||data.hours||data.instagram||data.facebook)&&<div style={{...contactLayout,borderTop:"1px solid var(--site-line, #d6dedb)",paddingTop:18}}>
    {phone&&<a className={styles.call} style={{...linkStyle,display:"inline-flex",alignItems:"center",justifyContent:"center",gap:12,boxSizing:"border-box",borderRadius:9,padding:"12px 18px",background:"var(--site-accent, #24594b)",color:"var(--site-onaccent, #fff)",fontSize:16,fontWeight:650}} href={phone}>{data.phone}<span aria-hidden="true">↗</span></a>}
    {whatsapp&&<a style={linkStyle} href={whatsapp} target="_blank" rel="noopener noreferrer">WhatsApp · {data.whatsapp}</a>}
    {data.email&&<a style={linkStyle} href={"mailto:"+encodeURIComponent(data.email).replace(/%40/g,"@")}>{data.email}</a>}
    {data.hours&&<span style={{color:"var(--site-muted, #53635d)"}}>{data.hours}</span>}
    {(data.instagram||data.facebook)&&<div style={{display:"flex",flexWrap:"wrap",gap:16,marginTop:3}}>
     {data.instagram&&<a style={linkStyle} href={"https://www.instagram.com/"+encodeURIComponent(data.instagram)+"/"} target="_blank" rel="noopener noreferrer">Instagram ↗</a>}
     {data.facebook&&<a style={linkStyle} href={"https://www.facebook.com/"+encodeURIComponent(data.facebook)} target="_blank" rel="noopener noreferrer">Facebook ↗</a>}
    </div>}
   </div>}
  </div>
 </section>;
}
