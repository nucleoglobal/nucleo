// Only explicitly supplied, public business information is stored here.
export const institutionalLimits={name:120,phone:15,whatsapp:15,email:254,street:160,number:20,complement:80,neighborhood:100,city:100,uf:2,cep:9,creci:40,cnpj:18,instagram:30,facebook:80,hours:120} as const;
export type SiteInstitutional={ [K in keyof typeof institutionalLimits]:string };
export const siteStates="AC AL AP AM BA CE DF ES GO MA MT MS MG PA PB PR PE PI RJ RN RS RO RR SC SP SE TO".split(" ");
export function emptyInstitutional():SiteInstitutional{return Object.fromEntries(Object.keys(institutionalLimits).map(k=>[k,""])) as SiteInstitutional;}
const phonePattern=/^\([0-9]{2}\) [0-9]{4,5}-[0-9]{4}$/;
export function formatInstitutionalPhone(input:string){
 let n=input.replace(/\D/g,"");if(n.length>11&&n.startsWith("55"))n=n.slice(2);n=n.slice(0,11);
 if(n.length<=2)return n.length?"("+n:"";
 const rest=n.slice(2);return "("+n.slice(0,2)+") "+(rest.length>4?rest.slice(0,-4)+"-"+rest.slice(-4):rest);
}
export function formatInstitutionalCep(input:string){const n=input.replace(/\D/g,"").slice(0,8);return n.length>5?n.slice(0,5)+"-"+n.slice(5):n;}
export function formatInstitutionalCnpj(input:string){const n=input.toUpperCase().replace(/[^0-9A-Z]/g,"").slice(0,14);return [n.slice(0,2),n.slice(2,5),n.slice(5,8)].filter(Boolean).join(".")+(n.length>8?"/"+n.slice(8,12):"")+(n.length>12?"-"+n.slice(12):"");}
export function institutionalPhoneHref(phone:string,whatsapp=false){if(!phonePattern.test(phone))return undefined;const n="55"+phone.replace(/\D/g,"");return whatsapp?"https://wa.me/"+n:"tel:+"+n;}
export function institutionalIssues(v:SiteInstitutional):string[]{
 const issues:string[]=[];
 for(const key of ["phone","whatsapp"] as const)if(v[key]&&!phonePattern.test(v[key]))issues.push(key==="phone"?"Telefone":"WhatsApp");
 if(v.email&&!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v.email))issues.push("E-mail");
 if(v.cep&&!/^[0-9]{5}-[0-9]{3}$/.test(v.cep))issues.push("CEP");
 if(v.cnpj&&!/^[0-9A-Z]{2}\.[0-9A-Z]{3}\.[0-9A-Z]{3}\/[0-9A-Z]{4}-[0-9]{2}$/.test(v.cnpj))issues.push("CNPJ");
 if(v.uf&&!siteStates.includes(v.uf))issues.push("Estado");
 if(v.instagram&&!/^[A-Za-z0-9._]+$/.test(v.instagram))issues.push("Instagram");
 if(v.facebook&&!/^[A-Za-z0-9._-]+$/.test(v.facebook))issues.push("Facebook");
 return issues;
}
export function validInstitutional(value:unknown):value is SiteInstitutional{
 if(!value||typeof value!=="object"||Array.isArray(value))return false;
 const v=value as SiteInstitutional;const keys=Object.keys(institutionalLimits) as (keyof SiteInstitutional)[];
 return Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k)&&typeof v[k]==="string"&&v[k].length<=institutionalLimits[k]&&!/[\u0000-\u001f\u007f-\u009f]/.test(v[k]))&&institutionalIssues(v).length===0;
}
export function institutionalAddress(v:SiteInstitutional){
 return [[v.street,v.number].filter(Boolean).join(", "),v.complement,v.neighborhood,[v.city,v.uf].filter(Boolean).join(" / "),v.cep].filter(Boolean).join(" · ");
}
