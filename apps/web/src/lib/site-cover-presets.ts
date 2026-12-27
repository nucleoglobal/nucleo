// Curated illustrative images (original generated architecture, not actual listings).
export const siteCoverPresets=[
 {id:"01",file:"01.webp",name:"Casa contemporânea"},
 {id:"02",file:"02.webp",name:"Horizonte urbano"},
 {id:"03",file:"03.webp",name:"Interiores sofisticados"},
 {id:"04",file:"04.webp",name:"Arquitetura minimalista"},
 {id:"05",file:"05.webp",name:"Bairro arborizado"},
 {id:"06",file:"06.webp",name:"Residência de alto padrão"},
 {id:"07",file:"07.webp",name:"Casa e jardim"},
 {id:"08",file:"08.webp",name:"Vista panorâmica"},
 {id:"09",file:"09.webp",name:"Entrada residencial"},
 {id:"10",file:"10.webp",name:"Lar contemporâneo"}
] as const;
export function siteCoverPreset(id:unknown){return typeof id==="string"?siteCoverPresets.find(p=>p.id===id)??null:null;}
