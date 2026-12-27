export type DirectoryEntry={id:string;name:string;kind:"company"|"independent";uf:string;creci_number:string;count:number;average:number|null;rank:number|null;properties:number;logo_id?:string|null};
export type DirectoryResult={total:number;items:DirectoryEntry[]};
export const directoryKind=(v:unknown)=>v==="company"||v==="independent"?v:"all";
export const directoryPage=(v:unknown)=>typeof v==="string"&&/^\d{1,6}$/.test(v)?Math.max(1,Number(v)):1;
export const directoryHref=(kind:string,q:string,page=1)=>"/profissionais?"+new URLSearchParams({kind,q,page:String(page)});
