"use client";
import {NucleoIcon} from "../../../../../packages/ui/icons";
import {useActionState,useEffect,useState,useRef,type FormEvent} from "react";
import {NumericInput} from "../components/numeric-input";
import {categoryLabels,money} from "../../lib/panel";
import {contactTerms,valuationDetailLabels,valuationPhotoSlots,valuationPhoneValid,readValuation,type Valuation} from "../../lib/valuation";
import {requestValuation,revokeContact,uploadValuationPhoto,type State} from "./actions";
import {useRouter} from "next/navigation";
const states="AC AL AP AM BA CE DF ES GO MA MT MS MG PA PB PR PE PI RJ RN RS RO RR SC SP SE TO".split(" ");
function PhotoPreview({file,onRemove,disabled}:{file:File;onRemove:()=>void;disabled:boolean}){
 const [url,setUrl]=useState("");useEffect(()=>{const next=URL.createObjectURL(file);setUrl(next);return ()=>URL.revokeObjectURL(next);},[file]);
 return <div className="valuation-photo-preview">{url&&<img src={url} alt="Foto selecionada"/>}<button type="button" onClick={onRemove} disabled={disabled} aria-label="Remover foto">×</button></div>;
}
type Draft=Record<string,string>;
const newDraft=():Draft=>({purpose:"sale",category:"apartment",uf:"PR",city:"Curitiba"});
const portalSteps=["Imóvel","Características","Condomínio","Fotos","Contato"];
const professionalSteps=["Imóvel","Características","Condomínio"];
type FieldsProps={draft:Draft;onChange:(name:string,value:string)=>void};
function TextField({draft,onChange,name,label,placeholder,mode,required=false,maxLength=160,type="text",wide=false,min,max,minLength,autoComplete}:{draft:Draft;onChange:FieldsProps["onChange"];name:string;label:string;placeholder?:string;mode?:"numeric"|"decimal"|"tel";required?:boolean;maxLength?:number;type?:string;wide?:boolean;min?:number;max?:number;minLength?:number;autoComplete?:string}){
 return <label className={"panel-field"+(wide?" valuation-wide":"")}><span>{label}{required&&<span className="valuation-required"> *</span>}</span>{["expected_price","condo_fee","iptu"].includes(name)?<NumericInput name={name} money value={draft[name]??""} onValueChange={v=>onChange(name,v)} required={required} maxLength={maxLength} placeholder={placeholder}/>:<input name={name} type={type} value={draft[name]??""} onChange={e=>onChange(name,e.target.value)} maxLength={maxLength} inputMode={mode} placeholder={placeholder} required={required} min={min} max={max} minLength={minLength} autoComplete={autoComplete}/>}</label>;
}
function SelectField({draft,onChange,name,label,options,empty=false}:{draft:Draft;onChange:FieldsProps["onChange"];name:string;label:string;options:[string,string][];empty?:boolean}){
 return <label className="panel-field"><span>{label}</span><select name={name} value={draft[name]??""} onChange={e=>onChange(name,e.target.value)}>{empty&&<option value="">Não informado</option>}{options.map(([val,label])=><option value={val} key={val}>{label}</option>)}</select></label>;
}
function NotesField({draft,onChange,name,label,placeholder}:{draft:Draft;onChange:FieldsProps["onChange"];name:string;label:string;placeholder:string}){
 return <label className="panel-field valuation-wide valuation-notes-field"><span>{label}</span><textarea name={name} value={draft[name]??""} onChange={e=>onChange(name,e.target.value)} rows={5} maxLength={1500} placeholder={placeholder}/><small className="valuation-character-count">{(draft[name]??"").length}/1.500</small></label>;
}
function LocationFields(props:FieldsProps){
 const field=(key:keyof typeof valuationDetailLabels,placeholder?:string,mode?:"numeric"|"decimal",wide=false)=><TextField {...props} name={key} label={valuationDetailLabels[key]} placeholder={placeholder} mode={mode} wide={wide}/>;
 return <><div className="valuation-fields"><SelectField {...props} name="purpose" label="Finalidade" options={[["sale","Venda"],["rent","Locação"]]}/><SelectField {...props} name="category" label="Tipo do imóvel" options={Object.entries(categoryLabels)}/><SelectField {...props} name="uf" label="Estado" options={states.map(v=>[v,v])}/><TextField {...props} name="city" label="Cidade" required minLength={2} maxLength={100}/><TextField {...props} name="neighborhood" label="Bairro" placeholder="Ex.: Água Verde" required minLength={2} maxLength={100} wide/></div>
 <section className="valuation-field-section"><h3>Endereço completo</h3><div className="valuation-fields">{field("postal_code","00000-000","numeric")}{field("street_number","Número")}{field("street","Rua ou avenida",undefined,true)}{field("complement","Apartamento ou unidade",undefined,true)}</div></section></>;
}
function CharacteristicsFields(props:FieldsProps){
 const field=(key:keyof typeof valuationDetailLabels,placeholder?:string,mode?:"numeric"|"decimal")=><TextField {...props} name={key} label={valuationDetailLabels[key]} placeholder={placeholder} mode={mode}/>;
 const select=(key:keyof typeof valuationDetailLabels,options:string[])=><SelectField {...props} name={key} label={valuationDetailLabels[key]} options={options.map(x=>[x,x])} empty/>;
 return <div className="valuation-fields valuation-characteristics"><TextField {...props} name="area" label="Área privativa (m²)" placeholder="Ex.: 85" required mode="decimal" maxLength={12}/>{field("total_area","Ex.: 110","decimal")}{[["bedrooms","Quartos"],["suites","Suítes"],["parking","Vagas"]].map(([k,v])=><TextField key={k} {...props} name={k} label={v} type="number" min={0} max={100} placeholder="Não informado"/>)}{field("bathrooms","Ex.: 2","numeric")}{field("floor","Ex.: 5")}{field("year","Ex.: 2018","numeric")}{select("condition",["Novo","Excelente estado","Bom estado","Necessita reforma","Em construção"])}{select("furnishing",["Sem mobília","Semimobiliado","Mobiliado"])}{field("expected_price","Valor pretendido","decimal")}<NotesField {...props} name="features" label="Diferenciais do imóvel" placeholder="Ex.: sacada com churrasqueira, vista livre, face norte, quintal, acabamentos…"/></div>;
}
function CondominiumFields(props:FieldsProps){
 const field=(key:keyof typeof valuationDetailLabels,placeholder?:string,mode?:"numeric"|"decimal",wide=false)=><TextField {...props} name={key} label={valuationDetailLabels[key]} placeholder={placeholder} mode={mode} wide={wide}/>;
 return <div className="valuation-fields"><SelectField {...props} name="condo" label="Possui condomínio" options={[["Sim","Sim"],["Não","Não"]]} empty/>{field("building_name","Nome do empreendimento")}{field("condo_fee","Ex.: 550","decimal")}{field("iptu","Ex.: 1200","decimal")}<NotesField {...props} name="condo_features" label="Comodidades do condomínio" placeholder="Ex.: piscina, academia, portaria 24 horas, spa, quadra, marketplace…"/><NotesField {...props} name="notes" label="Informações adicionais" placeholder="Outras características importantes para entender o imóvel."/></div>;
}
type UploadItem={file:File;slot:string};
function Report({item,professional}:{item:Valuation;professional:boolean}){
 const r=item.report,c=item.criteria;
 if(!professional&&!r)return <article className="valuation-report" id={"avaliacao-"+item.id}><div className="valuation-report-head"><div><h2>{categoryLabels[c.category]} · {c.neighborhood}</h2><p>{c.city}, {c.uf} · {String(c.area).replace(".",",")} m² · {c.purpose==="sale"?"Venda":"Locação"}</p></div></div>{item.consent?.revoked_at?<p className="valuation-note">Contato cancelado.</p>:<><p>Em breve enviaremos a avaliação.</p><form action={revokeContact.bind(null,item.id)}><button type="submit" className="panel-secondary">Cancelar contato</button></form></>}</article>;
 if(!r)return null;
 return <article className="valuation-report" id={"avaliacao-"+item.id}>
 <div className="valuation-report-head"><div><p className="section-kicker">{professional?"Resultado":"Avaliação disponível"}</p><h2>{categoryLabels[c.category]} · {c.neighborhood}</h2><p>{c.city}, {c.uf} · {c.area} m² · {c.purpose==="sale"?"Venda":"Locação"}</p></div><span className="valuation-sample">{r.method==="manual-reviewed-v1"?"Revisada pelo Núcleo":r.sample_count+" comparáveis"}</span></div>
 {r.status==="estimated"&&r.mid_cents!==null&&r.low_cents!==null&&r.high_cents!==null&&r.sqm_cents!==null?<><div className="valuation-number"><span>{r.method==="manual-reviewed-v1"?"Referência de valor revisada":"Referência de preço anunciado"}</span><strong>{money(r.mid_cents)}{c.purpose==="rent"?<small>/mês</small>:null}</strong><div className="valuation-range"><i style={{left:(r.high_cents===r.low_cents?50:Math.max(0,Math.min(100,(r.mid_cents-r.low_cents)/(r.high_cents-r.low_cents)*100)))+"%"}}/></div><div className="valuation-range-labels"><span>{money(r.low_cents)}</span><span>{money(r.high_cents)}</span></div></div><p className="valuation-note">Mediana: {money(r.sqm_cents)}/m². Faixa central dos preços anunciados por m², ajustada à área informada. Não representa preço de venda efetivada nem laudo de avaliação.</p></>:<div className="valuation-insufficient"><h3>Amostra ainda insuficiente</h3><p>Encontramos {r.sample_count} de pelo menos cinco imóveis comparáveis necessários para indicar uma faixa com responsabilidade. Não vamos atribuir um valor sem dados suficientes.</p></div>}
 {r.method!=="manual-reviewed-v1"&&<details className="valuation-comparables"><summary>Imóveis usados na análise ({r.sample_count})</summary>{r.comparables.length?<div className="valuation-table"><table><thead><tr><th>Imóvel</th><th>Área</th><th>Quartos</th><th>Preço anunciado</th></tr></thead><tbody>{r.comparables.map((p,i)=><tr key={p.id}><td><a href={"/imovel/"+p.id+"?purpose="+c.purpose} target="_blank" rel="noreferrer">Comparável {i+1} ↗</a></td><td>{p.area} m²</td><td>{p.bedrooms??"—"}</td><td>{money(p.price_cents)}</td></tr>)}</tbody></table></div>:<p>Nenhum comparável encontrado.</p>}</details>}
 {item.photos&&item.photos.length>0&&<div className="valuation-report-photos"><h3>Fotos enviadas ({item.photos.length})</h3><div className="valuation-photo-grid">{item.photos.map(slot=><a key={slot} href={"/avaliar/foto/"+item.id+"/"+slot} target="_blank" rel="noreferrer"><img loading="lazy" src={"/avaliar/foto/"+item.id+"/"+slot} alt={"Foto "+slot}/></a>)}</div></div>}
 <p className="valuation-note">{r.method==="manual-reviewed-v1"?"Referência elaborada após análise profissional. Não representa garantia de preço de venda ou locação.":"Fonte: ofertas publicadas no Núcleo, sem repetir o mesmo imóvel. Mesma região, tipo e finalidade; área dentro de ±30% e características próximas quando informadas. A disponibilidade pode mudar."}</p>{r.review_note&&<div className="valuation-report-photos"><h3>Observações da análise</h3><p className="public-description">{r.review_note}</p></div>}
 {!professional&&item.consent&&<div className="valuation-consent-status">{item.consent.revoked_at?<span>Contato cancelado.</span>:<><span>Solicitação de atendimento registrada.</span><form action={revokeContact.bind(null,item.id)}><button type="submit" className="panel-secondary">Cancelar contato</button></form></>}</div>}
 {professional&&<button className="panel-secondary valuation-print" onClick={()=>{const el=document.getElementById("avaliacao-"+item.id);if(!el)return;el.classList.add("valuation-print-active");document.body.dataset.valuationPrint=item.id;try{window.print();}finally{delete document.body.dataset.valuationPrint;el.classList.remove("valuation-print-active");}}}>Imprimir relatório</button>}
 </article>;
}
export function ValuationUI({org,history,loggedIn=true}:{org:string|null;history:Valuation[];loggedIn?:boolean}){
 const router=useRouter();
 const [draft,setDraft]=useState<Draft>(newDraft);
 const [step,setStep]=useState(0);
 const [furthest,setFurthest]=useState(0);
 const [localMessage,setLocalMessage]=useState("");
 const [showForm,setShowForm]=useState(true);
 const formRef=useRef<HTMLFormElement>(null);
 const wizardRef=useRef<HTMLElement>(null);
 const resultRef=useRef<HTMLDivElement>(null);
 const onChange=(name:string,value:string)=>{setDraft(previous=>({...previous,[name]:value}));setLocalMessage("");};
 const [files,setFiles]=useState<File[]>([]);
 const [photoNotice,setPhotoNotice]=useState("");
 const [failed,setFailed]=useState<UploadItem[]>([]);
 const [uploaded,setUploaded]=useState<string[]>([]);
 const [retrying,setRetrying]=useState(false);
 const [progress,setProgress]=useState("");
 const input=useRef<HTMLInputElement>(null);
 const busyRef=useRef(false);
 const professional=org!==null;
 const steps=professional?professionalSteps:portalSteps;
 const fields={draft,onChange};
 async function sendPhotos(id:string,items:UploadItem[]){
  const failures:UploadItem[]=[],successes:string[]=[];
  for(const [i,item] of items.entries()){
   setProgress("Enviando foto "+(i+1)+" de "+items.length+"…");
   const data=new FormData();data.set("photo",item.file);
   try{const result=await uploadValuationPhoto(id,item.slot,data);if(result.success)successes.push(item.slot);else failures.push(item);}
   catch{failures.push(item);}
  }
  setUploaded(previous=>Array.from(new Set([...previous,...successes])));
  setFailed(failures);setProgress("");if(failures.length)setPhotoNotice(failures.length+" foto(s) não foram enviadas. Você pode tentar novamente sem gerar outra avaliação.");
  else setPhotoNotice(items.length?"Fotos enviadas com sucesso.":"");
  return {successes,failures};
 }
 const [state,action,pending]=useActionState(async (previous:State,form:FormData):Promise<State>=>{
  if(busyRef.current)return previous;busyRef.current=true;
  try{
   setProgress("");setFailed([]);setUploaded([]);setPhotoNotice("");setLocalMessage("");
   const result=await requestValuation(org,previous,form);
   if(result.result&&!professional){
    const items=files.map((file,i)=>({file,slot:valuationPhotoSlots[i]}));
    const photos=await sendPhotos(result.result.id,items);
    setFiles([]);setShowForm(false);router.refresh();
    return {...result,result:{...result.result,photos:photos.successes}};
   }
   if(result.result)setShowForm(false);
   return result;
  }finally{busyRef.current=false;}
 },{message:""});
 async function retry(){
  if(!state.result||busyRef.current||!failed.length)return;
  busyRef.current=true;setRetrying(true);
  try{await sendPhotos(state.result.id,failed);router.refresh();}finally{setRetrying(false);busyRef.current=false;}
 }
 function addFiles(incoming:File[]){
  const valid=incoming.filter(f=>f.size>0&&f.size<=5242880&&["image/jpeg","image/png","image/webp"].includes(f.type));
  const merged=[...files,...valid].filter((f,i,a)=>a.findIndex(g=>g.name===f.name&&g.size===f.size&&g.lastModified===f.lastModified)===i);
  setFiles(merged.slice(0,25));
  setPhotoNotice(valid.length!==incoming.length?"Algumas fotos não foram aceitas. Use JPG, PNG ou WebP de até 5 MB.":merged.length>25?"Você pode selecionar até 25 fotos.":"");
 }
 const [theme,setTheme]=useState("light");useEffect(()=>{if(localStorage.getItem("nucleo-portal-theme")==="dark")setTheme("dark");},[]);
 useEffect(()=>{if(state.result&&!showForm)resultRef.current?.scrollIntoView({behavior:"smooth",block:"start"});},[state.result,showForm]);
 function goTo(index:number){setStep(index);setLocalMessage("");setFurthest(previous=>Math.max(previous,index));requestAnimationFrame(()=>wizardRef.current?.scrollIntoView({behavior:"smooth",block:"start"}));}
 function validStage(index:number){
  const section=formRef.current?.querySelector<HTMLElement>('[data-valuation-step="'+index+'"]');
  const invalid=Array.from(section?.querySelectorAll<HTMLInputElement|HTMLSelectElement|HTMLTextAreaElement>("input,select,textarea")??[]).find(el=>!el.checkValidity());
  if(invalid){setStep(index);setLocalMessage("Confira os campos obrigatórios desta etapa.");requestAnimationFrame(()=>{invalid.focus();invalid.reportValidity();});return false;}
  if(index===1){
   const values=new FormData(formRef.current!);
   if(!readValuation(values)){setStep(1);setLocalMessage("Confira a área privativa e os números de quartos, suítes e vagas.");return false;}
  }
  if(!professional&&index===4&&!valuationPhoneValid(draft.phone??"")){setStep(index);setLocalMessage("Informe um telefone válido com DDD.");return false;}
  return true;
 }
 function next(){if(validStage(step))goTo(Math.min(step+1,steps.length-1));}
 function onSubmit(e:FormEvent<HTMLFormElement>){
  if(step<steps.length-1){e.preventDefault();next();return;}
  for(let i=0;i<steps.length;i++)if(!validStage(i)){e.preventDefault();return;}
 }
 function startNew(){setDraft(newDraft());setStep(0);setFurthest(0);setFiles([]);setFailed([]);setUploaded([]);setPhotoNotice("");setLocalMessage("");setShowForm(true);requestAnimationFrame(()=>wizardRef.current?.scrollIntoView({behavior:"smooth",block:"start"}));}
 const stepCopy=[["Identifique o imóvel","Informe o tipo, a finalidade e a localização."],["Características do imóvel","Quanto mais detalhes você informar, melhor será a análise."],["Condomínio e diferenciais","Descreva a estrutura e outras informações que valorizam o imóvel."],["Fotos do imóvel","Adicione fotografias para complementar a ficha. Elas são privadas."],["Seu contato","Confirme seu telefone para receber a avaliação."]];
 const content=<div className="valuation-layout valuation-wizard-layout"><section className="valuation-intro valuation-wizard-intro"><div><p className="section-kicker">{professional?"Análise comparativa de mercado":"Avaliação gratuita"}</p><h1>{professional?"Avalie com dados.":"Quanto vale o seu imóvel?"}</h1><p>{professional?"Compare imóveis anunciados e gere uma referência de preço.":"Descubra uma referência de preço para vender ou alugar o seu imóvel com atendimento do Núcleo."}</p></div>{!professional&&<div className="valuation-benefits"><span>Sem custo</span><span>Dados reais do portal</span><span>Atendimento imobiliário</span></div>}</section>
 {!loggedIn?<section className="valuation-form-card valuation-login-card"><h2>Comece sua avaliação</h2><p>Entre ou crie uma conta gratuita para solicitar uma avaliação com atendimento e consultar seu histórico.</p><div className="valuation-login"><a className="panel-primary" href="/entrar?next=avaliar">Entrar</a><a className="panel-secondary" href="/cadastro?next=avaliar">Criar conta</a></div></section>:showForm?<section ref={wizardRef} className="valuation-form-card valuation-wizard-card">
 <div className="valuation-stepper" aria-label="Etapas da avaliação">{steps.map((label,i)=><button key={label} type="button" disabled={pending||retrying||i>furthest} aria-current={i===step?"step":undefined} className={i===step?"current":i<step?"completed":""} onClick={()=>{if(i<step)goTo(i);else if(i>step&&validStage(step))goTo(i);}}><span className="valuation-step-number">{i<step?"✓":i+1}</span><span className="valuation-step-label">{label}</span></button>)}</div>
 <div className="valuation-step-progress"><i style={{width:(step+1)/steps.length*100+"%"}}/></div>
 <div className="valuation-stage-heading"><span>Etapa {step+1} de {steps.length}</span><h2>{stepCopy[step][0]}</h2><p>{stepCopy[step][1]}</p></div>
 <form ref={formRef} action={action} onSubmit={onSubmit} noValidate className="valuation-form"><fieldset disabled={pending||retrying}>
 <div data-valuation-step={0} hidden={step!==0}><LocationFields {...fields}/></div>
 <div data-valuation-step={1} hidden={step!==1}><CharacteristicsFields {...fields}/></div>
 <div data-valuation-step={2} hidden={step!==2}><CondominiumFields {...fields}/></div>
 {!professional&&<><div data-valuation-step={3} hidden={step!==3}>
 <div className="valuation-upload-zone" onDragOver={e=>e.preventDefault()} onDrop={e=>{e.preventDefault();if(!pending&&!retrying)addFiles(Array.from(e.dataTransfer.files));}}><input ref={input} type="file" accept="image/jpeg,image/png,image/webp" multiple hidden aria-label="Selecionar fotos do imóvel" onChange={e=>{addFiles(Array.from(e.target.files??[]));e.target.value="";}}/><div className="valuation-upload-icon" aria-hidden="true"><NucleoIcon name="upload" size={32}/></div><strong>{files.length?files.length+" de 25 fotos selecionadas":"Arraste as imagens para cá"}</strong><p>JPG, PNG ou WebP. Até 25 fotos de 5 MB cada.</p><button type="button" className="panel-secondary" disabled={pending||retrying||files.length>=25} onClick={()=>input.current?.click()}>Selecionar fotos</button></div>{files.length>0&&<div className="valuation-photo-grid">{files.map((file,i)=><PhotoPreview key={file.name+"-"+file.size+"-"+file.lastModified} file={file} disabled={pending||retrying} onRemove={()=>setFiles(prev=>prev.filter((_,j)=>j!==i))}/>)}</div>}{photoNotice&&<p role="status" className="panel-feedback">{photoNotice}</p>}
 </div><div data-valuation-step={4} hidden={step!==4}><div className="valuation-contact valuation-contact-stage"><TextField {...fields} name="phone" label="Telefone / WhatsApp" type="tel" required maxLength={24} autoComplete="tel" placeholder="(41) 99999-9999"/><label className="valuation-check"><input type="checkbox" name="contact" value="yes" required checked={draft.contact==="yes"} onChange={e=>onChange("contact",e.target.checked?"yes":"")}/><span>{contactTerms}</span></label></div></div></>}
 <div className="valuation-wizard-actions">{step>0?<button type="button" className="panel-secondary" disabled={pending} onClick={()=>goTo(step-1)}>Voltar</button>:<span className="valuation-fields-hint">* Campos obrigatórios</span>}<button type="submit" className="panel-primary valuation-submit" disabled={retrying||pending}>{pending?(progress||(professional?"Analisando comparáveis…":"Enviando solicitação…")):step<steps.length-1?"Continuar":professional?"Calcular avaliação":"Solicitar avaliação gratuita"}{!pending&&step<steps.length-1&&<span aria-hidden="true">→</span>}</button></div>
 </fieldset>{(localMessage||state.message)&&<p role="alert" className="panel-feedback property-error">{localMessage||state.message}</p>}</form>
 </section>:<section className="valuation-form-card valuation-done"><div><h2>Avaliação solicitada</h2>{professional&&<p>Confira o resultado abaixo.</p>}</div><button type="button" className="panel-secondary" disabled={retrying} onClick={startNew}>Nova avaliação</button></section>}
 {failed.length>0&&state.result&&<section className="valuation-form-card valuation-upload-retry"><p role="status">{photoNotice}</p><button type="button" className="panel-primary" disabled={retrying||pending} onClick={()=>void retry()}>{retrying?(progress||"Enviando…"):"Tentar enviar as fotos novamente"}</button></section>}
 <div ref={resultRef} className="valuation-results">{state.result&&<Report item={{...(history.find(v=>v.id===state.result?.id)??state.result),photos:Array.from(new Set([...(history.find(v=>v.id===state.result?.id)?.photos??[]),...(state.result.photos??[]),...uploaded]))}} professional={professional}/>} {history.filter(v=>v.id!==state.result?.id).length>0&&<><h2>Histórico de avaliações</h2>{history.filter(v=>v.id!==state.result?.id).map(v=><Report key={v.id} item={v} professional={professional}/>)}</>}</div></div>;
 return professional?content:<main className="portal public-portal valuation-page" data-theme={theme}><header className="topbar"><a className="brand" href="/">núcleo<span className="brand-dot">.</span></a><a className="header-login" href="/">Voltar ao portal</a></header>{content}<footer className="site-footer"><span>núcleo.</span><span>© 2026 Núcleo</span></footer></main>;
}
