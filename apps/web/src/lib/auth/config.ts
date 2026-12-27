export function authConfig() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  if (!url || !key) return null;
  return {url, key};
}
// Never derive email redirects from the request Host header.
export function platformOrigin(configured=process.env.NUCLEO_PUBLIC_ORIGIN, mode=process.env.NODE_ENV):string|null {
 if(!configured)return mode==="production"?null:"http://localhost:3000";
 try {
  const u=new URL(configured);
  if(u.username||u.password||u.pathname!=="/"||u.search||u.hash)return null;
  if(u.protocol!=="https:"&&!(mode!=="production"&&u.protocol==="http:"&&["localhost","127.0.0.1"].includes(u.hostname)))return null;
  return u.origin;
 }catch{return null;}
}
export function authReturnTarget(next:unknown):string|undefined{return next==="avaliar"||next==="credito/financiamento"||next==="credito/garantia"||typeof next==="string"&&/^profissionais\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(next)?String(next):undefined;}
export function authDestination(next:unknown){const target=authReturnTarget(next);return target?"/"+target:next==="redefinir"?"/redefinir-senha":"/conta";}
