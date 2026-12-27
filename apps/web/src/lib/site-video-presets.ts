// Only reviewed and licensed silent clips may be installed in public/site-videos.
export const siteVideoPresets=[
 {id:"architecture",name:"Terraço contemporâneo",duration:20},
 {id:"pool",name:"Residência com piscina",duration:11},
 {id:"interiors",name:"Interiores de alto padrão",duration:11},
 {id:"aerial",name:"Vista aérea residencial",duration:20}
] as const;
export function siteVideoPreset(id:unknown){return typeof id==="string"?siteVideoPresets.find(p=>p.id===id)??null:null;}
