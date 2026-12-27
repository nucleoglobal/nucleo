import type {CatalogRegion} from "./catalog.ts";
// Curitiba's official neighborhood enumeration (municipal government, checked 25/12/2026).
// https://mid.curitiba.pr.gov.br/2019/00281520.pdf#page=6
export const curitibaNeighborhoods=[
 "Centro","São Francisco","Centro Cívico","Alto da Glória","Alto da Rua XV","Cristo Rei","Jardim Botânico","Rebouças","Água Verde","Batel","Bigorrilho","Mercês","Bom Retiro","Ahú","Juvevê","Cabral","Hugo Lange","Jardim Social","Tarumã","Capão da Imbuia","Cajuru","Jardim das Américas","Guabirotuba","Prado Velho","Parolin","Guaíra","Portão","Vila Izabel","Seminário","Campina do Siqueira","Vista Alegre","Pilarzinho","São Lourenço","Boa Vista","Bacacheri","Bairro Alto","Uberaba","Hauer","Fanny","Lindóia","Novo Mundo","Fazendinha","Santa Quitéria","Campo Comprido","Mossunguê","Santo Inácio","Cascatinha","São João","Taboão","Abranches","Cachoeira","Barreirinha","Santa Cândida","Tingui","Atuba","Boqueirão","Xaxim","Capão Raso","Orleans","São Braz","Butiatuvinha","Lamenha Pequena","Santa Felicidade","Alto Boqueirão","Sítio Cercado","Pinheirinho","São Miguel","Augusta","Riviera","Caximba","Campo de Santana","Ganchinho","Umbará","Tatuquara","Cidade Industrial de Curitiba"
] as const;
// The geographic reference does not depend on available inventory. Use it for
// interactive searches only; published-catalog regions remain separate for SEO.
const locationKey=(value:string)=>value.trim().toLocaleLowerCase("pt-BR").normalize("NFD").replace(/[\u0300-\u036f]/g,"");
export function searchLocationRegions(registered:readonly CatalogRegion[]=[]):CatalogRegion[]{
 const unique=new Map<string,CatalogRegion>();
 for(const row of [...curitibaNeighborhoods.map(neighborhood=>({neighborhood,city:"Curitiba",uf:"PR"})),...registered]){
  const city=row.city?.trim(),neighborhood=row.neighborhood?.trim(),uf=row.uf?.trim().toUpperCase();
  if(!city||!neighborhood||!uf)continue;
  const key=[neighborhood,city,uf].map(locationKey).join("|");
  if(!unique.has(key))unique.set(key,{neighborhood,city,uf});
 }
 return [...unique.values()];
}
export function siteLocationOptions(regions:readonly string[],cities:readonly string[]=[]){
 const unique=new Map<string,string>();
 for(const value of [...regions,...cities,"Curitiba",...curitibaNeighborhoods,"Alto da XV","Ecoville","CIC"]){
  const name=value.trim();if(name)unique.set(locationKey(name),name);
 }
 return [...unique.values()].sort((a,b)=>a.localeCompare(b,"pt-BR"));
}
export function siteLocation(value:unknown):string{
 return typeof value==="string"&&value.trim().length>0&&value.trim().length<=100&&!/[\u0000-\u001f\u007f]/.test(value)?value.trim():"all";
}
