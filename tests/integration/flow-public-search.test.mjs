import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {emptyIntent} from "../../apps/web/src/lib/search-intent.ts";
import {canInterpretPublicQuery,mergeFlowSearch} from "../../apps/web/src/lib/flow-search-contract.ts";
import {ipRateKey,visitorDigest,signSearchIntent,verifySearchIntent} from "../../apps/web/src/lib/flow-search-token.ts";
import {exploreHref,readExploreFilters} from "../../apps/web/src/lib/explore-filters.ts";
const secret="a".repeat(64),now=1700000000000,regions=[{neighborhood:"Batel",city:"Curitiba",uf:"PR"}];
test("semantic model may add supported meaning but may not replace deterministic constraints",()=>{
 const q="Apartamento no Batel com 3 quartos até 900 mil, espaço para home office sem piscina";
 const i=mergeFlowSearch(q,regions,{...emptyIntent(),categories:["house"],locations:["São Paulo"],beds:1,maxPrice:100000000,amenities:["office","pool"]});
 assert.deepEqual(i.categories,["apartment"]);assert.deepEqual(i.locations,["Batel"]);assert.equal(i.beds,3);assert.equal(i.maxPrice,90000000);assert.deepEqual(i.amenities,["office"]);
 assert.equal(mergeFlowSearch(q,regions,{...emptyIntent(),beds:999999}),null);
 assert.equal(mergeFlowSearch(q,regions,{...emptyIntent(),sql:"select *"}),null);
 assert.deepEqual(mergeFlowSearch("Quero morar bem",[],{...emptyIntent(),locations:["Batel"]}).locations,[]);
});
test("obvious personal identifiers are never sent to external AI",()=>{
 assert.equal(canInterpretPublicQuery("Apartamento no Batel com 3 quartos até 900 mil"),true);
 assert.equal(canInterpretPublicQuery("Contato nome@example.com"),false);
 assert.equal(canInterpretPublicQuery("Meu fone 41 99999-1234"),false);
 assert.equal(canInterpretPublicQuery("Meu CPF 123.456.789-01"),false);
 assert.equal(canInterpretPublicQuery("a".repeat(401)),false);
});
test("integrity tokens are short-lived and bound to exact search and site scope",()=>{
 const q="Apartamento no Batel",i={...emptyIntent(),categories:["apartment"],locations:["Batel"]};
 const token=signSearchIntent(secret,q,"portal",i,now);
 assert.deepEqual(verifySearchIntent(secret,token,q,"portal",now),i);
 assert.equal(verifySearchIntent(secret,token,q,"site-a",now),null);
 assert.equal(verifySearchIntent(secret,token,"Casa","portal",now),null);
 assert.equal(verifySearchIntent(secret,token,q,"portal",now+31*60000),null);
 assert.equal(verifySearchIntent(secret,token.slice(0,-1)+(token.endsWith("0")?"1":"0"),q,"portal",now),null);
 assert.equal(new URL(exploreHref(readExploreFilters({q}),2,token),"https://example.test").searchParams.get("flow"),token);
});
test("IP quota keys normalize IPv6 subnet and IPv4-mapped addresses; no raw address in hash",()=>{
 assert.equal(ipRateKey("192.0.2.4"),"192.0.2.4");
 assert.equal(ipRateKey("::ffff:192.0.2.4"),"192.0.2.4");
 assert.equal(ipRateKey("2001:db8:abcd:1::43"),ipRateKey("2001:db8:abcd:1:ab:cd:ef:12"));
 assert.equal(ipRateKey("192.0.2.4, 192.0.2.5"),null);
 assert.match(visitorDigest(secret,"192.0.2.4"),/^[a-f0-9]{64}$/);
 assert.notEqual(visitorDigest(secret,"192.0.2.4"),visitorDigest(secret,"192.0.2.5"));
});
test("paid calls occur only on explicit POST, not SSR or pagination",()=>{
 const read=p=>readFileSync(new URL("../../apps/web/src/"+p,import.meta.url),"utf8");
 const route=read("app/api/search/interpret/route.ts");
 assert.match(route,/export async function POST/);assert.doesNotMatch(route,/export async function GET/);
 assert.match(route,/FLOW_SEARCH_TRUST_PROXY/);assert.match(route,/visitorDigest/);assert.match(route,/boundedBody/);assert.match(route,/signSearchIntent/);
 for(const path of ["app/explorar/page.tsx","app/s/site-page.tsx"]){assert.match(read(path),/readFlowIntent/);assert.doesNotMatch(read(path),/invokePublicSearch|requestFlowSearch/);}
 assert.doesNotMatch(read("lib/flow-search-client.ts"),/FLOW_OPENAI|SERVICE_ROLE|SIGNING_SECRET/);
});
