"use client";
import {useState,useTransition,useEffect} from "react";
import type {SiteSnapshot} from "../../../lib/agency-sites";
import {siteCoverPresets} from "../../../lib/site-cover-presets";
import {treatLogoPixels,logoBounds,type LogoTreatment} from "../../../lib/logo-treatment";
import {polishFlatLogo,logoOutputSize} from "../../../lib/logo-finish";
import {SiteVideoUI} from "./video-ui";
import {BrandLogo} from "../../demonstracao/sites/brand-logo";
import {changeSiteCover,changeSiteLogo} from "./cover-actions";

function useImagePreview(file:File|null){
 const [url,setUrl]=useState<string|null>(null);
 useEffect(()=>{if(!file){setUrl(null);return;}const value=URL.createObjectURL(file);setUrl(value);return()=>URL.revokeObjectURL(value);},[file]);
 return url;
}
export function CoverUI({org,snapshot,connected,dirty,onChange}:{org:string;snapshot:SiteSnapshot;connected:boolean;dirty:boolean;onChange:(s:SiteSnapshot)=>void}){
 const [videoBusy,setVideoBusy]=useState(false);
 const [coverFile,setCoverFile]=useState<File|null>(null),[logoFile,setLogoFile]=useState<File|null>(null),[preset,setPreset]=useState<string|null>(null),[message,setMessage]=useState(""),[pending,startTransition]=useTransition();
 const originalLogoPreview=useImagePreview(logoFile),coverPreview=useImagePreview(coverFile);
 const [brandMode,setBrandMode]=useState<"name"|"logo">(snapshot.draft_logo_id?"logo":"name"),[treatment,setTreatment]=useState<LogoTreatment>("auto"),[treatedPreview,setTreatedPreview]=useState<{source:string;url:string;removed:boolean}|null>(null),[previewError,setPreviewError]=useState(false);
 useEffect(()=>{
  if(!originalLogoPreview||treatment!=="auto")return;
  let cancelled=false;const img=new Image();
  img.onload=()=>{try{if(img.naturalWidth*img.naturalHeight>25000000)throw new Error("Image size");const scale=Math.min(1,1200/img.naturalWidth,1200/img.naturalHeight),canvas=document.createElement("canvas");canvas.width=Math.max(1,Math.round(img.naturalWidth*scale));canvas.height=Math.max(1,Math.round(img.naturalHeight*scale));const ctx=canvas.getContext("2d");if(!ctx)throw new Error("Canvas");ctx.drawImage(img,0,0,canvas.width,canvas.height);const pixels=ctx.getImageData(0,0,canvas.width,canvas.height),removed=treatLogoPixels(pixels.data,canvas.width,canvas.height);const bounds=logoBounds(pixels.data,canvas.width,canvas.height);canvas.width=bounds.width;canvas.height=bounds.height;ctx.putImageData(pixels,-bounds.left,-bounds.top);const cropped=ctx.getImageData(0,0,canvas.width,canvas.height);let finished=canvas;if(polishFlatLogo(cropped.data,canvas.width,canvas.height)){ctx.putImageData(cropped,0,0);const size=logoOutputSize(canvas.width,canvas.height);finished=document.createElement("canvas");finished.width=size.width;finished.height=size.height;const out=finished.getContext("2d");if(!out)throw new Error("Canvas");out.imageSmoothingEnabled=true;out.imageSmoothingQuality="high";out.drawImage(canvas,0,0,size.width,size.height);}if(!cancelled)setTreatedPreview({source:originalLogoPreview,url:finished.toDataURL("image/png"),removed});}catch{if(!cancelled)setPreviewError(true);}};
  img.onerror=()=>{if(!cancelled)setPreviewError(true);};img.src=originalLogoPreview;return()=>{cancelled=true;};
 },[originalLogoPreview,treatment]);
 const currentTreatment=treatedPreview?.source===originalLogoPreview?treatedPreview:null;
 const logoPreview=treatment==="auto"?currentTreatment?.url:originalLogoPreview;
 const logoProcessing=!!logoFile&&treatment==="auto"&&!currentTreatment&&!previewError;
 function chooseLogo(file:File|null){setPreviewError(false);setTreatedPreview(null);setTreatment("auto");setLogoFile(file&&file.size>5*1024*1024?null:file);setMessage(file&&file.size>5*1024*1024?"Selecione uma logo de até 5 MB.":"");}

 const ready=connected&&!!snapshot.draft&&!dirty,logoReady=ready&&!videoBusy&&Object.hasOwn(snapshot,"draft_logo_id"),coverReady=ready&&!videoBusy&&Object.hasOwn(snapshot,"draft_cover_id");
 function save(kind:"logo"|"cover",clear=false){
  const file=kind==="logo"?logoFile:coverFile;
  if(!(kind==="logo"?logoReady:coverReady)||pending||(!clear&&!file&&!(kind==="cover"&&preset)))return;
  const form=new FormData();
  if(clear)form.set("clear","1");else if(kind==="cover"&&preset)form.set("preset",preset);else if(file){form.set(kind,file);if(kind==="logo")form.set("logoTreatment",treatment);}
  setMessage("");
  startTransition(async()=>{
   try{const r=await (kind==="logo"?changeSiteLogo:changeSiteCover)(org,snapshot.revision,form);
    setMessage(r.message);if(r.snapshot)onChange(r.snapshot);if(r.ok&&r.snapshot){if(kind==="logo"){setLogoFile(null);setTreatedPreview(null);setPreviewError(false);setBrandMode(clear?"name":"logo");}else{setCoverFile(null);setPreset(null);}}
   }catch{setMessage("Não foi possível salvar a imagem. Tente novamente em instantes.");}
  });
 }
 return <section className="panel-section site-cover-panel">
 <div className="panel-section-heading"><div><h2>Marca e mídia</h2><p className="panel-help">Personalize a marca e a capa do site.</p></div></div>
 {!ready&&<p className="panel-feedback" role="status">{connected?"Salve as configurações do rascunho antes de editar as imagens.":"Não foi possível carregar as imagens."}</p>}
 <section className="site-image-section"><div className="site-image-heading"><div><h3>Logo</h3><p className="panel-help">Aparece no cabeçalho e no rodapé do site.</p></div></div>
 <div className="site-brand-mode" role="group" aria-label="Identidade do site"><button type="button" className="panel-secondary" aria-pressed={brandMode==="name"} disabled={!logoReady||pending} onClick={()=>{setBrandMode("name");chooseLogo(null);}}>Somente nome</button><button type="button" className="panel-secondary" aria-pressed={brandMode==="logo"} disabled={!logoReady||pending} onClick={()=>setBrandMode("logo")}>Com logo</button></div>
 <div className="site-logo-grid"><div className="site-logo-preview">{brandMode==="name"?<strong>{snapshot.draft?.brand??"Sua marca"}</strong>:logoProcessing?<span role="status">Tratando imagem…</span>:logoPreview?<BrandLogo key={logoPreview} src={logoPreview} adapt={treatment==="auto"} alt="Prévia da logo selecionada"/>:snapshot.draft_logo_id?<BrandLogo key={snapshot.draft_logo_id} src={"/api/site-logo/"+snapshot.draft_logo_id} alt="Logo do site no rascunho"/>:<span className="panel-help">Envie sua logo</span>}</div><div className="site-cover-options">{brandMode==="name"?<><p className="panel-help">O nome da imobiliária será usado no cabeçalho e no rodapé.</p>{snapshot.draft_logo_id&&<button className="panel-primary" type="button" disabled={!logoReady||pending} onClick={()=>save("logo",true)}>Salvar somente nome</button>}</>:<><label className="panel-field"><span>Enviar logo</span><input key={"logo-"+snapshot.draft_logo_id} type="file" accept="image/jpeg,image/png,image/webp" disabled={!logoReady||pending} onChange={e=>chooseLogo(e.target.files?.[0]??null)}/></label><p className="panel-help">PNG, JPG ou WebP, até 5 MB. Para melhor nitidez, prefira PNG com fundo transparente e pelo menos 1.200 px.</p>{logoFile&&<><div className="site-brand-mode" role="group" aria-label="Tratamento da logo"><button type="button" className="panel-secondary" aria-pressed={treatment==="auto"} disabled={pending} onClick={()=>{setPreviewError(false);setTreatment("auto");}}>Automático</button><button type="button" className="panel-secondary" aria-pressed={treatment==="original"} disabled={pending} onClick={()=>setTreatment("original")}>Manter original</button></div>{treatment==="auto"&&currentTreatment&&<small className="panel-help" role="status">{currentTreatment.removed?"Fundo uniforme removido.":"Fundo preservado; margens ajustadas quando necessário."}</small>}{previewError&&treatment==="auto"&&<small role="status">Não foi possível pré-visualizar. Selecione outra imagem ou mantenha a original.</small>}</>}<div className="site-cover-actions"><button className="panel-primary" type="button" disabled={!logoReady||!logoFile||pending||logoProcessing||(previewError&&treatment==="auto")} onClick={()=>save("logo")}>{pending?"Salvando…":"Salvar logo"}</button></div></>}</div></div>
 </section>
 <section className="site-image-section"><div className="site-image-heading"><div><h3>Imagem de capa</h3><p className="panel-help">Envie uma fotografia própria ou escolha uma das imagens ilustrativas da galeria.</p></div></div>
 <div className="site-cover-grid"><div className="site-cover-preview">{preset?<img src={"/site-covers/"+siteCoverPresets.find(p=>p.id===preset)?.file} alt="Prévia da capa selecionada"/>:coverPreview?<img src={coverPreview} alt="Prévia da imagem enviada"/>:snapshot.draft_cover_id?<img src={"/api/site-cover/"+snapshot.draft_cover_id} alt="Capa personalizada do rascunho"/>:<div><strong>Capa automática</strong><p>Usa uma fotografia dos imóveis publicados.</p></div>}</div><div className="site-cover-options"><label className="panel-field"><span>Enviar imagem própria</span><input key={"cover-"+snapshot.draft_cover_id+"-"+(preset??"custom")} type="file" accept="image/jpeg,image/png,image/webp" disabled={!coverReady||pending} onChange={e=>{setCoverFile(e.target.files?.[0]??null);setPreset(null);}}/></label>{coverFile&&<small className="panel-help">{coverFile.name}</small>}<p className="panel-help">Formato horizontal 16:9 · recomendado 1920 × 1080 px ou maior. JPG, PNG ou WebP, até 5 MB.</p><div className="site-cover-actions"><button className="panel-primary" type="button" disabled={!coverReady||(!coverFile&&!preset)||pending} onClick={()=>save("cover")}>{pending?"Salvando…":"Salvar capa"}</button>{snapshot.draft_cover_id&&<button className="panel-secondary" type="button" disabled={!coverReady||pending} onClick={()=>save("cover",true)}>Usar capa automática</button>}</div></div></div>
 <div className="site-image-heading site-cover-gallery-heading"><div><h3>Galeria de capas</h3><p className="panel-help">Imagens ilustrativas de arquitetura. Escolha uma e salve como capa.</p></div></div>
 <div className="site-cover-gallery">{siteCoverPresets.map(p=><button className="site-cover-choice" style={{width:"100%",maxWidth:194,minWidth:0}} key={p.id} type="button" aria-pressed={preset===p.id} disabled={!coverReady||pending} onClick={()=>{setPreset(p.id);setCoverFile(null);setMessage("");}}><img src={"/site-covers/"+p.file} width={192} height={108} alt="" loading="lazy" decoding="async" style={{display:"block",width:"100%",maxWidth:192,height:"auto",maxHeight:108,objectFit:"cover"}}/><span><strong>{p.name}</strong>{preset===p.id&&<small>Selecionada</small>}</span></button>)}</div>
 {preset&&<div className="site-cover-gallery-action"><button type="button" className="panel-secondary" disabled={pending} onClick={()=>setPreset(null)}>Cancelar seleção</button><button type="button" className="panel-primary" disabled={!coverReady||pending} onClick={()=>save("cover")}>Usar esta capa</button></div>}
 </section>
 <SiteVideoUI org={org} snapshot={snapshot} ready={connected&&!!snapshot.draft&&!dirty} pending={pending} onChange={onChange} onBusy={setVideoBusy}/>
 {message&&<p role="status" className="panel-feedback">{message}</p>}{snapshot.published&&(snapshot.draft_cover_id!==snapshot.published_cover_id||snapshot.draft_logo_id!==snapshot.published_logo_id||snapshot.draft_video_id!==snapshot.published_video_id)&&<p className="panel-help">A mídia do site público só muda quando você publicar as alterações.</p>}
 </section>;
}
