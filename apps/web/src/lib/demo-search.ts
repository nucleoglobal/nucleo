// Pure deterministic prototype search. No AI, external data or production listings.
export type Purpose = "sale" | "rent";
export type DemoProperty = {
  id: string; purpose: Purpose; category: "Apartamento" | "Casa" | "Sobrado";
  neighborhood: string; bedrooms: number; parking: number; area: number;
  price: number; features: readonly string[]; advertiserCount: number; featured?: boolean;
};

export const demoProperties: readonly DemoProperty[] = [
  {id:"D01",purpose:"sale",category:"Apartamento",neighborhood:"Água Verde",bedrooms:3,parking:2,area:98,price:790000,features:["Varanda","Face norte"],advertiserCount:3,featured:true},
  {id:"D02",purpose:"sale",category:"Apartamento",neighborhood:"Batel",bedrooms:2,parking:1,area:76,price:735000,features:["Varanda","Academia"],advertiserCount:2,featured:true},
  {id:"D03",purpose:"sale",category:"Casa",neighborhood:"Santa Felicidade",bedrooms:4,parking:3,area:228,price:1850000,features:["Piscina","Espaço gourmet"],advertiserCount:2,featured:true},
  {id:"D04",purpose:"sale",category:"Sobrado",neighborhood:"Portão",bedrooms:3,parking:2,area:126,price:720000,features:["Espaço gourmet"],advertiserCount:1},
  {id:"D05",purpose:"sale",category:"Apartamento",neighborhood:"Bigorrilho",bedrooms:3,parking:2,area:105,price:920000,features:["Vista livre","Varanda"],advertiserCount:2},
  {id:"D06",purpose:"rent",category:"Apartamento",neighborhood:"Água Verde",bedrooms:2,parking:1,area:64,price:2600,features:["Varanda"],advertiserCount:2,featured:true},
  {id:"D07",purpose:"rent",category:"Apartamento",neighborhood:"Batel",bedrooms:2,parking:1,area:74,price:3500,features:["Academia","Piscina"],advertiserCount:1,featured:true},
  {id:"D08",purpose:"rent",category:"Casa",neighborhood:"Santa Felicidade",bedrooms:3,parking:2,area:155,price:4200,features:["Espaço gourmet"],advertiserCount:2},
  {id:"D09",purpose:"sale",category:"Apartamento",neighborhood:"Cabral",bedrooms:2,parking:1,area:82,price:670000,features:["Varanda","Vista livre"],advertiserCount:1},
  {id:"D10",purpose:"sale",category:"Sobrado",neighborhood:"Juvevê",bedrooms:3,parking:2,area:142,price:1040000,features:["Espaço gourmet"],advertiserCount:2},
  {id:"D11",purpose:"rent",category:"Apartamento",neighborhood:"Bigorrilho",bedrooms:3,parking:2,area:112,price:4900,features:["Vista livre"],advertiserCount:2},
  {id:"D12",purpose:"sale",category:"Casa",neighborhood:"Santa Felicidade",bedrooms:3,parking:2,area:156,price:980000,features:["Espaço gourmet"],advertiserCount:1},
];

const normalize = (s: string) => s.normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase();
const numericWords: Record<string, number> = {um:1,uma:1,dois:2,duas:2,tres:3,quatro:4,cinco:5};
const parseCount = (value?:string) => value ? (numericWords[value] ?? Number(value)) : undefined;

export function searchDemo(query: string, purpose: Purpose) {
  const q = normalize(query);
  const filters: string[] = [];
  const category = (["Apartamento","Casa","Sobrado"] as const).find(c => new RegExp("\\b"+normalize(c)+"s?\\b").test(q));
  const neighborhood = [...new Set(demoProperties.map(p=>p.neighborhood))].find(n=>q.includes(normalize(n)));
  const bedrooms = parseCount(q.match(/\b(\d+|um|uma|dois|duas|tres|quatro|cinco)\s+(?:quartos?|dormitorios?)/)?.[1]);
  const parking = parseCount(q.match(/\b(\d+|um|uma|dois|duas|tres|quatro|cinco)\s+vagas?/ )?.[1]);
  const money = q.match(/(?:ate|maximo(?: de)?|orcamento(?: de)?)\s*\s*(?:r\$\s*)?(\d[\d.,]*)(?:\s*(milhoes|milhao|mil))?/);
  let maxPrice: number|undefined;
  if (money) {
    let value = Number(money[1].replace(/\./g,"").replace(",","."));
    if (money[2]==="mil") value *= 1000;
    if (money[2]==="milhao" || money[2]==="milhoes") value *= 1000000;
    if(Number.isFinite(value)&&value>0) maxPrice=value;
  }
  const features = [...new Set(demoProperties.flatMap(p=>[...p.features]))].filter(f=>q.includes(normalize(f)));
  if(category) filters.push(category);
  if(neighborhood) filters.push(neighborhood);
  if(bedrooms!==undefined) filters.push(`+${bedrooms} quartos`);
  if(parking!==undefined) filters.push(`+${parking} vagas`);
  if(maxPrice!==undefined) filters.push(`Até ${new Intl.NumberFormat("pt-BR",{style:"currency",currency:"BRL",maximumFractionDigits:0}).format(maxPrice)}`);
  filters.push(...features);
  const properties = demoProperties.filter(p=>p.purpose===purpose && (!category||p.category===category) && (!neighborhood||p.neighborhood===neighborhood) && (bedrooms===undefined||p.bedrooms>=bedrooms) && (parking===undefined||p.parking>=parking) && (maxPrice===undefined||p.price<=maxPrice) && features.every(f=>p.features.includes(f)));
  return { properties, filters };
}

export type ExplorePurpose = Purpose | "all";
export const allRegions = [...new Set(demoProperties.map(property => property.neighborhood))].sort((a,b)=>a.localeCompare(b,"pt-BR"));

/** Highlight region applies only to the featured section. The rest of the inventory
 * remains visible below, without repeating the properties already featured. */
export function exploreDemo(purpose: ExplorePurpose, featuredRegion: string) {
  const inventory = demoProperties.filter(property => purpose==="all" || property.purpose===purpose);
  const featured = inventory.filter(property => property.featured && (featuredRegion==="all" || property.neighborhood===featuredRegion));
  const featuredIds = new Set(featured.map(property=>property.id));
  return { featured, regular: inventory.filter(property=>!featuredIds.has(property.id)), count: inventory.length };
}
