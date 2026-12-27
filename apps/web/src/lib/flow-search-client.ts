// Called only from an explicit user submit; never from page load or pagination.
export async function requestFlowSearch(query:string,slug?:string):Promise<string|undefined>{
 if(!query.trim())return undefined;
 try{
  const r=await fetch("/api/search/interpret"+(slug?"?slug="+encodeURIComponent(slug):""),{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({query:query.trim().slice(0,400)}),signal:AbortSignal.timeout(11000),cache:"no-store"});
  if(!r.ok)return undefined;const body=await r.json();
  return typeof body.token==="string"&&body.token.length<=4500?body.token:undefined;
 }catch{return undefined;}
}
