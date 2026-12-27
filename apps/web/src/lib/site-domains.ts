export type SiteDomain={hostname:string;challenge:string;verified_at:string|null};
export function validDomain(value:unknown):value is string{
 return typeof value==="string"&&value.length>=4&&value.length<=232&&!/[^a-z0-9.-]/.test(value)&&/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$/.test(value)&&/\.[a-z][a-z0-9-]*$/.test(value)&&!/(^|\.)(localhost|local|internal|test|example|invalid|onion|arpa)$/.test(value);
}
export function domainHostname(value:string){return value.trim().toLowerCase().replace(/\.$/,"");}
export const verificationRecord=(hostname:string)=>"_nucleo-verification."+hostname;
export const verificationValue=(challenge:string)=>"nucleo-site="+challenge;
export function hasDomainProof(records:string[][],challenge:string){return records.some(chunks=>chunks.join("")===verificationValue(challenge));}
export function isPlatformHost(host:string,platforms:string[]){return platforms.some(p=>p===host||host.endsWith("."+p));}
