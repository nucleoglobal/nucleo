import {parseBrazilianDecimal} from "./number-format.ts";
// Public listing facts only. Arbitrary text, addresses, owners and contacts never reach the model.
import {condominiumGroups,readCondominiumAmenities,readCondominiumOther} from "./condominium.ts";
import {categoryLabels,parseBRL} from "./panel.ts";
export type DescriptionFact={key:string;text:string};
export type DescriptionBalance={remaining:number;total:number};
export const descriptionFields=["category","purpose","price","city","uf","neighborhood","area_m2","total_area_m2","bedrooms","suites","bathrooms","parking","furnishing","condition","features","condo_status","condo_amenities","condo_other","condo_cents","iptu_annual_cents"] as const;
const amenities=["sacada","varanda","piscina","elevador","churrasqueira","academia","salão de festas","playground","portaria 24 horas","face norte","face leste","face oeste","face sul","vista livre","home office","jardim","quintal","área de serviço","ar-condicionado","closet","lavabo","móveis planejados","espaço gourmet","bicicletário","quadra esportiva","pet place","brinquedoteca","coworking","lareira","aquecimento a gás"];
const safePlace=(s:string)=>/^[\p{L}\p{M} .'-]{2,90}$/u.test(s)&&!/(?:https?|www\.|@)/i.test(s)?s:"";
const money=(v:number)=>new Intl.NumberFormat("pt-BR",{style:"currency",currency:"BRL"}).format(v/100);
export function descriptionFacts(form:FormData,identity?:{category:string;purpose:string;price_cents:number}){
 const get=(k:string)=>{const v=form.get(k);return typeof v==="string"&&v.length<=2000?v.trim():"";};
 const category=identity?.category??get("category"),purpose=identity?.purpose??get("purpose");
 if(!Object.hasOwn(categoryLabels,category)||!["sale","rent"].includes(purpose))return null;
 const label=category==="commercial"?"Imóvel comercial":category==="rural"?"Imóvel rural":category==="other"?"Imóvel":categoryLabels[category as keyof typeof categoryLabels];
 const facts:DescriptionFact[]=[];
 const add=(key:string,text:string)=>facts.push({key,text});
 const city=safePlace(get("city")),neighborhood=safePlace(get("neighborhood")),uf=/^[A-Z]{2}$/.test(get("uf"))?get("uf"):"";
 if(city||neighborhood)add("location",[neighborhood,city,uf].filter(Boolean).join(", "));
 for(const [key,name] of [["area_m2","área privativa"],["total_area_m2","área total"]] as const){
  const raw=get(key),n=parseBrazilianDecimal(raw);
  if(n!==null&&n>0&&n<=1000000000)add(key,n.toLocaleString("pt-BR")+" m² de "+name);
 }
 for(const [key,singular,plural] of [["bedrooms","quarto","quartos"],["suites","suíte","suítes"],["bathrooms","banheiro","banheiros"],["parking","vaga","vagas"]] as const){
  const raw=get(key),n=Number(raw);
  if(/^\d{1,3}$/.test(raw)&&n<=100)add(key,n===0?"sem "+plural:n+" "+(n===1?singular:plural));
 }
 for(const [key,options] of [["furnishing",{none:"sem mobília",partial:"mobília parcial",full:"mobília completa"}],["condition",{new:"imóvel novo",good:"em bom estado",renovation:"precisa de reforma",under_construction:"em construção"}]] as const){
  const value=get(key);if(Object.hasOwn(options,value))add(key,(options as Record<string,string>)[value]);
 }
 const bedValue=get("bedrooms"),suiteValue=get("suites");
 if(/^\d{1,3}$/.test(bedValue)&&/^\d{1,3}$/.test(suiteValue)&&Number(suiteValue)>Number(bedValue))return null;
 const selected=[...new Set(get("features").toLocaleLowerCase("pt-BR").split(/[,;\n]+/).map(v=>v.trim()).filter(v=>amenities.includes(v)))];
 for(const [i,v] of selected.entries())add("amenity_"+i,v);
 const common=readCondominiumAmenities(form),other=readCondominiumOther(form);
 if(!common||other===null)return null;
 if(get("condo_status")==="yes"){
  for(const [i,g] of condominiumGroups.entries()){
   const chosen=g.items.filter(v=>common.includes(v));if(chosen.length)add("condo_amenity_"+i,chosen.join(", "));
  }
  if(other)add("condo_other",other);
 }
 const price=identity?.price_cents??parseBRL(get("price"));
 if(price!==null&&Number.isSafeInteger(price)&&price>0)add("price",(purpose==="sale"?"valor de venda: ":"valor de locação: ")+money(price));
 for(const [key,name] of [["condo_cents","condomínio mensal"],["iptu_annual_cents","IPTU anual"]] as const){
  const raw=get(key),v=/^0(?:,0{1,2})?$/.test(raw)?0:parseBRL(raw);if(v!==null)add(key,name+": "+money(v));
 }
 return facts.length>=2?{category:label,purpose:purpose==="sale"?"venda":"locação",facts}:null;
}
type Facts=NonNullable<ReturnType<typeof descriptionFacts>>;
const openings=["location","property","invitation"] as const;
const emphasis=["property_first","condominium_first"] as const;
const closings=["visit","details","contact"] as const;
type EditorialPlan={opening:typeof openings[number];emphasis:typeof emphasis[number];closing:typeof closings[number]};
type EditorialResponse={order:string[];commercial:EditorialPlan;editorial:EditorialPlan};
const planSchema={type:"object",additionalProperties:false,properties:{
 opening:{type:"string",enum:openings},emphasis:{type:"string",enum:emphasis},closing:{type:"string",enum:closings}
},required:["opening","emphasis","closing"]};
export function descriptionSchema(facts:Facts){
 return {type:"object",additionalProperties:false,properties:{order:{type:"array",items:{type:"string",enum:facts.facts.map(f=>f.key)}},commercial:planSchema,editorial:planSchema},required:["order","commercial","editorial"]};
}
export const descriptionEditorialInstructions=[
 "Atue como um redator imobiliário brasileiro especializado em anúncios profissionais, inclusive de alto padrão.",
 "Escolha uma apresentação elegante, envolvente e natural; o texto final deve soar como uma apresentação de corretor experiente, não uma ficha técnica nem publicidade exagerada.",
 "Priorize características concretas e relevantes (metragem, ambientes, diferenciais, lazer, estrutura e localização). Organize os fatos de modo fluido; envie todos os identificadores exatamente uma vez no campo order.",
 "Crie dois planos editoriais diferentes: commercial, voltado ao interesse e à visita, e editorial, com narrativa mais refinada. Escolha opening (location: valorize a localização informada; property: apresente o imóvel; invitation: convide a conhecer), emphasis (property_first: comece pela unidade; condominium_first: comece pelas áreas comuns somente se houver comodidades informadas) e closing (visit, details, contact).",
 "Não confunda áreas comuns com características privativas. Não invente luz natural, vista, reforma, acabamento, segurança, localização privilegiada, exclusividade, valorização ou qualquer atributo não fornecido. Não prometa resultados. Evite clichês como 'seu sonho começa aqui', 'o imóvel dos sonhos', 'imperdível' e superlativos vazios.",
 "Use somente os valores permitidos pelo esquema. O servidor compõe a redação final usando fatos confirmados e construções editoriais aprovadas, sem acrescentar características."
].join(" ");
function validPlan(v:unknown):v is EditorialPlan{
 if(!v||typeof v!=="object"||Array.isArray(v))return false;
 const p=v as EditorialPlan;
 return Object.keys(p).length===3&&openings.includes(p.opening)&&emphasis.includes(p.emphasis)&&closings.includes(p.closing);
}
const joinNatural=(values:string[])=>values.length<2?values[0]??"":values.slice(0,-1).join(", ")+" e "+values[values.length-1];
const capitalize=(s:string)=>s.charAt(0).toLocaleUpperCase("pt-BR")+s.slice(1);
const punctuate=(s:string)=>/[.!?]$/.test(s.trim())?s.trim():s.trim()+".";
const closeText={visit:"Agende uma visita e conheça o imóvel de perto.",details:"Solicite mais detalhes e descubra se este imóvel atende ao que você procura.",contact:"Entre em contato para conhecer as informações da oferta e combinar uma visita."};
// Controlled editorial choices, exact facts and natural sentence composition.
// The provider selects emphasis and voice; it cannot inject arbitrary claims.
export function renderDescriptions(data:Facts,value:unknown):string[]|null{
 if(!value||typeof value!=="object"||Array.isArray(value))return null;
 const plan=value as EditorialResponse,order=plan.order,keys=data.facts.map(f=>f.key);
 if(Object.keys(plan).length!==3||!Array.isArray(order)||order.length!==keys.length||new Set(order).size!==keys.length||order.some(k=>!keys.includes(k))||!validPlan(plan.commercial)||!validPlan(plan.editorial))return null;
 const sorted=order.map(k=>data.facts.find(f=>f.key===k)!);
 const find=(key:string)=>sorted.find(f=>f.key===key)?.text;
 const location=find("location");
 const category=data.category.toLocaleLowerCase("pt-BR");
 const feminine=["casa"].includes(category);
 const demonstrative=(feminine?"esta ":"este ")+category;
 const offered=data.purpose==="venda"?"à venda":"disponível para locação";
 const base=demonstrative+" "+offered;
 const headline=capitalize(category)+" "+offered+(location?" em "+location:"");
 // A suite is part of the bedroom count, never an additional bedroom.
 const bedrooms=find("bedrooms"),suites=find("suites");
 const specs=sorted.filter(f=>["area_m2","total_area_m2","bedrooms","suites","bathrooms","parking"].includes(f.key))
  .filter(f=>!(f.key==="suites"&&bedrooms&&suites&&!suites.startsWith("sem ")))
  .map(f=>f.key==="bedrooms"&&suites&&!suites.startsWith("sem ")?f.text+" (sendo "+suites+")":f.key==="parking"&&!f.text.startsWith("sem")?f.text+" de garagem":f.text);
 const special=sorted.filter(f=>f.key.startsWith("amenity_")).map(f=>f.text);
 const shared=sorted.filter(f=>f.key.startsWith("condo_amenity_")).flatMap(f=>f.text.split(", "));
 const other=find("condo_other");
 const furnished=find("furnishing");
 const condition=find("condition");
 const furnishingText=furnished==="sem mobília"?"O imóvel é oferecido sem mobília.":furnished?"A unidade conta com "+furnished+".":"";
 const conditionText=condition==="imóvel novo"?"Trata-se de um imóvel novo.":condition==="em bom estado"?"O imóvel está em bom estado.":condition==="precisa de reforma"?"O imóvel precisa de reforma.":condition==="em construção"?"O imóvel está em construção.":"";
 const values=sorted.filter(f=>["price","condo_cents","iptu_annual_cents"].includes(f.key))
  .map(f=>punctuate(capitalize(f.text)));
 const extra=other?"Entre as demais comodidades informadas estão: "+punctuate(other):"";
 const support=[furnishingText,conditionText].filter(Boolean).join(" ");
 const objective=[
  headline+(specs.length?". "+capitalize(demonstrative)+" conta com "+joinNatural(specs)+".":"."),
  support,special.length?"A unidade possui "+joinNatural(special)+".":"",
  shared.length?"O condomínio dispõe de "+joinNatural(shared)+".":"",extra,
  values.join("\n"),"Consulte mais informações e agende uma visita."
 ].filter(Boolean).join("\n\n");
 function compose(p:EditorialPlan,style:"commercial"|"editorial"){
  const commonFirst=p.emphasis==="condominium_first"&&(shared.length>0||Boolean(other));
  const propertyLead=!commonFirst&&specs.length>0;
  const loc=location?" em "+location:"";
  const available=capitalize(demonstrative)+" está "+offered+loc;
  const lead=p.opening==="location"&&location
   ?propertyLead
    ?"Em "+location+", "+demonstrative+" reúne "+joinNatural(specs)+" e está "+offered+"."
    :"Em "+location+", "+demonstrative+" está "+offered+"."
   :p.opening==="invitation"
    ?propertyLead
     ?"Conheça "+base+loc+", com "+joinNatural(specs)+"."
     :"Conheça "+base+loc+"."
    :propertyLead
     ?available+" e conta com "+joinNatural(specs)+"."
     :available+".";
  const unit=[
   !propertyLead&&specs.length?(style==="editorial"?"Na unidade, a configuração contempla ":"O imóvel conta com ")+joinNatural(specs)+".":"",
   special.length?(style==="editorial"?"Entre as características que compõem a unidade estão ":"Entre os diferenciais da unidade, destacam-se ")+joinNatural(special)+".":"",
   support
  ].filter(Boolean).join(" ");
  const common=[
   shared.length?(commonFirst?"O condomínio dispõe de ":style==="editorial"?"A proposta se completa com a estrutura do condomínio, que dispõe de ":"Para complementar a experiência no imóvel, o condomínio oferece ")+joinNatural(shared)+".":"",
   extra
  ].filter(Boolean).join(" ");
  const sections=p.emphasis==="condominium_first"&&common?[common,unit]:[unit,common];
  return [lead,...sections,values.join("\n"),closeText[p.closing]].filter(Boolean).join("\n\n");
 }
 return [objective,compose(plan.commercial,"commercial"),compose(plan.editorial,"editorial")];
}
