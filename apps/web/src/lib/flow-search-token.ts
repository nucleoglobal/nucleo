// Server-only integrity token. No provider credentials or raw query are included.
import {createHmac,timingSafeEqual} from "node:crypto";
import {isIP} from "node:net";
import {validateIntent,type SearchIntent} from "./search-intent.ts";
const hmac=(secret:string,kind:string,value:string)=>createHmac("sha256",secret).update(kind+"\0"+value).digest("hex");
const normalized=(query:string)=>query.trim().slice(0,400);
export function flowSearchSecret(){const s=process.env.FLOW_SEARCH_SIGNING_SECRET;return s&&/^[a-f0-9]{64,128}$/i.test(s)?s:null;}
export function signSearchIntent(secret:string,query:string,scope:string,intent:SearchIntent,now=Date.now()){
 const payload=Buffer.from(JSON.stringify({v:1,exp:now+30*60*1000,q:hmac(secret,"query",normalized(query)),scope,intent}),"utf8").toString("base64url");
 return payload+"."+hmac(secret,"intent",payload);
}
export function verifySearchIntent(secret:string,token:unknown,query:string,scope:string,now=Date.now()):SearchIntent|null{
 if(typeof token!=="string"||token.length>4500||!/^[-_a-zA-Z0-9]+\.[a-f0-9]{64}$/.test(token))return null;
 const [payload,signature]=token.split(".");
 if(!timingSafeEqual(Buffer.from(signature,"hex"),Buffer.from(hmac(secret,"intent",payload),"hex")))return null;
 try{const v=JSON.parse(Buffer.from(payload,"base64url").toString("utf8"));
 return v.v===1&&Number.isSafeInteger(v.exp)&&v.exp>now&&v.exp<=now+30*60*1000&&v.scope===scope&&v.q===hmac(secret,"query",normalized(query))&&validateIntent(v.intent)?v.intent:null;}catch{return null;}
}
// Canonicalize IPv4-mapped addresses and IPv6 /64 to avoid rotating interface IDs.
export function ipRateKey(ip:string):string|null{
 const raw=ip.trim().toLowerCase();if(isIP(raw)===4)return raw;if(isIP(raw)!==6||raw.includes("%"))return null;
 let normalized:string;
 try{normalized=new URL("http://["+raw+"]/").hostname.slice(1,-1);}catch{return null;}
 const parts=normalized.split("::");const left=parts[0].split(":").filter(Boolean),right=parts.length>1?parts[1].split(":").filter(Boolean):[];
 const expanded=parts.length>1?[...left,...Array(8-left.length-right.length).fill("0"),...right]:left;
 if(expanded.length!==8)return null;
 const nums=expanded.map(p=>parseInt(p,16));
 if(nums.slice(0,5).every(n=>n===0)&&nums[5]===65535)return [nums[6]>>8,nums[6]&255,nums[7]>>8,nums[7]&255].join(".");
 return nums.slice(0,4).map(n=>n.toString(16)).join(":")+"::/64";
}
export function visitorDigest(secret:string,ip:string){const key=ipRateKey(ip);return key?hmac(secret,"visitor",key):null;}
export function readFlowIntent(token:unknown,query:string,scope:string){const secret=flowSearchSecret();return secret?verifySearchIntent(secret,token,query,scope):null;}
