// Retired candidate endpoint: prevents old clients from initiating per-visitor geocoding.
export async function POST(){
 return Response.json({error:"Atualize a página para usar o mapa."},{status:410,headers:{"Cache-Control":"no-store","X-Robots-Tag":"noindex"}});
}
