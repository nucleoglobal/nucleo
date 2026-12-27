export type SiteDemoRow={purpose:string;region:string;title:string;category:string;price:number;beds:number;parking:number;area:number};
const normalize=(text:string)=>text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g,"");
const words:Record<string,number>={um:1,uma:1,dois:2,duas:2,tres:3,quatro:4,cinco:5};
const formatPrice=(n:number)=>n.toLocaleString("pt-BR",{style:"currency",currency:"BRL",maximumFractionDigits:0});
export function parseSiteDemoQuery(query:string,regions:readonly string[]){
 const q=normalize(query);
 const category=/\b(?:apartamento[s]?|apto[s]?)\b/.test(q)?"Apartamento":/\b(?:casa[s]?|sobrado[s]?)\b/.test(q)?"Casa":undefined;
 const region=regions.find(r=>q.includes(normalize(r)));
 const purpose=/\b(?:alugar|aluguel|locacao|locar)\b/.test(q)?"rent":/\b(?:comprar|venda|compra)\b/.test(q)?"sale":undefined;
 const count=(term:string)=>{const value=q.match(new RegExp("\\b(\\d+|um|uma|dois|duas|tres|quatro|cinco)\\s+(?:"+term+")\\b"))?.[1];return value===undefined?undefined:words[value]??Number(value);};
 const beds=count("quartos?|dormitorios?"),parking=count("vagas?");
 const m=q.match(/(?:ate|maximo(?: de)?|orcamento(?: de)?)\s*(?:r\$\s*)?(\d[\d.,]*)(?:\s*(milhoes|milhao|mil))?/);
 let maxPrice:number|undefined;
 if(m){let value=Number(m[1].replace(/\./g,"").replace(",","."));if(m[2]==="mil")value*=1000;if(m[2]==="milhao"||m[2]==="milhoes")value*=1000000;if(Number.isFinite(value)&&value>0)maxPrice=value;}
 const features=[category,region,purpose==="rent"?"Locação":purpose==="sale"?"Venda":undefined,beds!==undefined?beds+"+ quartos":undefined,parking!==undefined?parking+"+ vagas":undefined,maxPrice!==undefined?"Até "+formatPrice(maxPrice):undefined].filter((v):v is string=>v!==undefined);
 return {category,region,purpose,beds,parking,maxPrice,features};
}
export function filterSiteDemoRows<T extends SiteDemoRow>(list:readonly T[],form:{purpose:string;region:string;query:string;category?:string},regions:readonly string[]){
 const parsed=parseSiteDemoQuery(form.query,regions);
 // Free text is a deterministic preview; unsupported requests do not fabricate matches.
 const unknown=Boolean(form.query.trim()&&!parsed.features.length);
 const rows=unknown?[]:list.filter(p=>(form.purpose==="all"||p.purpose===form.purpose)&&(form.region==="all"||p.region===form.region)&&(!form.category||form.category==="all"||p.category===form.category)&&(!parsed.category||p.category===parsed.category)&&(!parsed.region||p.region===parsed.region)&&(!parsed.purpose||p.purpose===parsed.purpose)&&(parsed.beds===undefined||p.beds>=parsed.beds)&&(parsed.parking===undefined||p.parking>=parsed.parking)&&(parsed.maxPrice===undefined||p.price<=parsed.maxPrice));
 return {rows,parsed,unknown};
}
