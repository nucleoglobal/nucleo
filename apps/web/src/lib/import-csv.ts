import {parseBRL} from "./panel.ts";
import {parseIntake} from "./intake.ts";
import {importRowLimit} from "./integrations.ts";
const normalized=(s:string)=>s.trim().normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase().replace(/[^a-z0-9]+/g,"_").replace(/^_|_$/g,"");
export const csvColumns=["codigo","titulo","tipo","finalidade","valor","rua","numero","bairro","cidade","uf","cep","complemento","area","area_total","quartos","suites","banheiros","vagas","condominio","iptu_anual","descricao","caracteristicas"] as const;
const aliases:Record<string,string[]>={codigo:["codigo","referencia","codigo_imovel","external_ref","reference","id"],titulo:["titulo","title","nome"],tipo:["tipo","categoria","category"],finalidade:["finalidade","negocio","purpose"],valor:["valor","preco","price"],rua:["rua","logradouro","street","endereco"],numero:["numero","street_number"],bairro:["bairro","neighborhood"],cidade:["cidade","city"],uf:["uf","estado","state"],cep:["cep","postal_code"],complemento:["complemento","complement"],area:["area","area_m2","area_privativa"],area_total:["area_total","total_area_m2"],quartos:["quartos","dormitorios","bedrooms"],suites:["suites"],banheiros:["banheiros","bathrooms"],vagas:["vagas","parking"],condominio:["condominio","condo"],iptu_anual:["iptu_anual","iptu"],descricao:["descricao","description"],caracteristicas:["caracteristicas","features"]};
const categories:Record<string,string>={apartamento:"apartment",apartment:"apartment",casa:"house",house:"house",sobrado:"townhouse",townhouse:"townhouse",terreno:"land",land:"land",comercial:"commercial",commercial:"commercial",rural:"rural",outro:"other",other:"other"};
const purposes:Record<string,string>={venda:"sale",sale:"sale",locacao:"rent",aluguel:"rent",rent:"rent"};
function delimiter(text:string){let semis=0,commas=0,inside=false;for(let i=0;i<text.length;i++){const c=text[i];if(c==='"'){if(inside&&text[i+1]==='"'){i++;continue;}inside=!inside;}else if(!inside){if(c==="\n"||c==="\r")break;if(c===";")semis++;if(c===",")commas++;}}return semis>=commas?";":",";}
export function parseCsv(text:string):string[][]{
 text=text.replace(/^\uFEFF/,"");if(text.includes("\0"))throw new Error("Arquivo CSV inválido.");
 const sep=delimiter(text),rows:string[][]=[];let row:string[]=[],field="",quoted=false,closed=false;
 const pushField=()=>{row.push(field);field="";closed=false;if(row.length>150)throw new Error("O CSV tem colunas demais para o formato suportado.");};
 const pushRow=()=>{pushField();if(row.some(v=>v.trim()))rows.push(row);row=[];if(rows.length>importRowLimit+1)throw new Error("Divida o arquivo em lotes de até 1.000 imóveis.");};
 for(let i=0;i<text.length;i++){const c=text[i];
  if(quoted){if(c==='"'){if(text[i+1]==='"'){field+='"';i++;}else{quoted=false;closed=true;}}else field+=c;}
  else if(c===sep){pushField();}
  else if(c==="\r"||c==="\n"){if(c==="\r"&&text[i+1]==="\n")i++;pushRow();}
  else if(c==='"'&&!field&&!closed){quoted=true;}
  else if(closed||c==='"'){throw new Error("Aspas inválidas no CSV.");}
  else field+=c;
 }
 if(quoted)throw new Error("Campo de texto com aspas não fechadas.");if(field||row.length||closed)pushRow();return rows;
}
export type ImportPayload={external_ref:string;title:string;category:string|null;purpose:string|null;price_cents:number|null;details:Record<string,string|number|string[]|null>|null;error?:string};
export function normalizeCsv(text:string):ImportPayload[]{
 const rows=parseCsv(text);if(rows.length<2)throw new Error("O arquivo precisa conter cabeçalho e pelo menos um imóvel.");
 const headers=rows[0].map(normalized),map:Record<string,number>={};
 for(const [key,names] of Object.entries(aliases)){const matches=headers.map((h,i)=>names.includes(h)?i:-1).filter(i=>i>=0);if(matches.length>1)throw new Error("Mais de uma coluna corresponde a "+key+".");if(matches.length)map[key]=matches[0];}
 const required=["codigo","titulo","tipo","finalidade","valor","rua","numero","bairro","cidade","uf"];
 const missing=required.filter(k=>map[k]===undefined);if(missing.length)throw new Error("Colunas obrigatórias ausentes: "+missing.join(", ")+". Use o modelo CSV.");
 return rows.slice(1).map(row=>{
  const get=(k:string)=>map[k]===undefined?"":(row[map[k]]??"").trim();
  const ref=get("codigo"),title=get("titulo"),categoryKey=normalized(get("tipo")),purposeKey=normalized(get("finalidade")),category=Object.hasOwn(categories,categoryKey)?categories[categoryKey]:null,purpose=Object.hasOwn(purposes,purposeKey)?purposes[purposeKey]:null,price=parseBRL(get("valor").replace(/^R\$\s*/,""));
  const form=new FormData();for(const [dest,src] of Object.entries({street:"rua",street_number:"numero",neighborhood:"bairro",city:"cidade",uf:"uf",postal_code:"cep",complement:"complemento",area_m2:"area",total_area_m2:"area_total",bedrooms:"quartos",suites:"suites",bathrooms:"banheiros",parking:"vagas",condo_cents:"condominio",iptu_annual_cents:"iptu_anual",description:"descricao",features:"caracteristicas"})){form.set(dest,dest==="uf"?get(src).toUpperCase():get(src));}
  const details=parseIntake(form);
  const error=row.length!==headers.length?"Quantidade de colunas diferente do cabeçalho.":!ref||ref.length>160?"Código externo obrigatório (até 160 caracteres).":title.length<3||title.length>180?"Título inválido.":!category?"Tipo de imóvel não reconhecido.":!purpose?"Finalidade inválida.":price===null?"Valor inválido (use o formato brasileiro).":!details?"Endereço ou características inválidos/incompletos.":undefined;
  return {external_ref:ref.slice(0,160),title:title.slice(0,180),category,purpose,price_cents:price,details,...(error?{error}:{})};
 });
}
