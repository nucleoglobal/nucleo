import {createHmac,timingSafeEqual} from "node:crypto";
export const recoveryCookie="nucleo-password-recovery";
export const recoveryLifetime=900;
const signature=(token:string,expires:number,secret:string)=>createHmac("sha256",secret).update("nucleo:password-recovery:"+expires+":"+token).digest("hex");
export const recoveryConfigured=()=>Boolean(process.env.NUCLEO_RECOVERY_SECRET && process.env.NUCLEO_RECOVERY_SECRET.length>=32);
export function recoveryProof(token:string,now=Date.now(),secret=process.env.NUCLEO_RECOVERY_SECRET){if(!secret||secret.length<32)return null;const expires=Math.floor(now/1000)+recoveryLifetime;return expires+"."+signature(token,expires,secret); }
export function validRecoveryProof(proof:string|undefined,token:string|undefined,now=Date.now(),secret=process.env.NUCLEO_RECOVERY_SECRET){
 if(!secret||secret.length<32||!token||!proof||!/^\d{10,12}\.[0-9a-f]{64}$/.test(proof))return false;
 const [expiry,mac]=proof.split("."),expires=Number(expiry),seconds=Math.floor(now/1000);
 return expires>seconds&&expires<=seconds+recoveryLifetime&&timingSafeEqual(Buffer.from(mac,"hex"),Buffer.from(signature(token,expires,secret),"hex"));
}
