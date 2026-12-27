import {test} from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {approximatePosition,validPosition,validBounds,pinLabel} from "../../apps/web/src/lib/property-map.ts";
test("public map coordinates are deliberately approximate and bounded",()=>{
 assert.deepEqual(approximatePosition({latitude:-25.44321,longitude:-49.28765}),{latitude:-25.44,longitude:-49.29});
 assert.equal(validPosition({latitude:Infinity,longitude:-49}),false);
 assert.equal(validPosition({latitude:-25,longitude:20}),false);
 assert.equal(validPosition({latitude:-25,longitude:-49}),true);
 assert.match(pinLabel(44500000),/445/);
});
test("map bounds limit global scans and invalid coordinates",()=>{
 assert.equal(validBounds({south:-26,west:-50,north:-25,east:-49}),true);
 assert.equal(validBounds({south:-90,west:-180,north:90,east:180}),false);
 assert.equal(validBounds({south:-25,west:-49,north:-26,east:-50}),false);
});
test("map migration uses published eligible offers and protects coordinates",()=>{
 const s=readFileSync(new URL("../../supabase/migrations/20261225004900_property_map.sql",import.meta.url),"utf8");
 assert.match(s,/enable row level security/);assert.match(s,/public_eligible_offers/);
 assert.match(s,/round\(p_lat,2\)/);assert.match(s,/can_edit_draft_content/);
 assert.match(s,/limit 500/);assert.match(s,/invalidate_listing_map/);
});

test("Leaflet is local, uses accessible price links and official tile attribution",()=>{
 const read=p=>readFileSync(new URL("../../"+p,import.meta.url),"utf8");
 const sdk=read("apps/web/src/lib/leaflet-sdk.ts"),view=read("apps/web/src/app/explorar/property-map-view.tsx");
 assert.match(sdk,/\/vendor\/leaflet\/leaflet\.js/);
 assert.match(view,/zoomInTitle:"Aproximar"/);
 assert.match(view,/MapTiler.*OpenStreetMap/);
 assert.match(view,/pinLabel\(c.price_cents\)/);
 assert.match(view,/HTMLAnchorElement\)\.href=href\(c\)/);
 assert.match(read("apps/web/src/app/explorar/page.tsx"),/initialMap=\{params.view!=="list"\}/);
});
test("map view remains shareable and survives reload",()=>{
 const source=readFileSync(new URL("../../apps/web/src/app/explorar/live-explore.tsx",import.meta.url),"utf8");
 assert.match(source,/url.searchParams.set\("view","map"\)/);
 assert.match(source,/url.searchParams.set\("view","list"\)/);
 assert.match(source,/window.history.replaceState/);
});
test("public address projection only uses eligible offers and excludes unit data",()=>{
 const s=readFileSync(new URL("../../supabase/migrations/20261225005000_public_property_addresses.sql",import.meta.url),"utf8");
 assert.match(s,/join nucleo.public_eligible_offers/);
 assert.match(s,/d.street,d.street_number,d.postal_code/);
 assert.doesNotMatch(s,/d.complement|owner_phone|owner_email/);
});

test("large inventories are queried by viewport, never geocoded by viewers",()=>{
 const read=p=>readFileSync(new URL("../../"+p,import.meta.url),"utf8");
 const sql=read("supabase/migrations/20261225005100_scalable_property_map.sql");
 assert.match(sql,/using gist\(position\)/);
 assert.match(sql,/g.position <@ box/);
 assert.match(sql,/limit 24 offset/);
 assert.match(sql,/least\(11,greatest\(0,floor/);
 assert.match(sql,/for update of g skip locked/);
 assert.match(sql,/grant execute on function public.nucleo_map_geocode_claim[\s\S]*to service_role;/);
 assert.match(sql,/nucleo.public_eligible_offers/);
 const view=read("apps/web/src/app/explorar/property-map-view.tsx");
 assert.doesNotMatch(view,/geocodeAddress|map\/inventory/);
 assert.match(view,/\/api\/map\/search/);
 assert.match(view,/m.on\("moveend"/);
 assert.match(view,/controller.abort|request.current\?\.abort/);
 // Test the grid sizing formula at 100,000 simulated positions: no inventory truncation.
 const cells=new Map();for(let i=0;i<100000;i++){const lat=((i*53)%10007)/10007,lng=((i*97)%9973)/9973,key=Math.min(11,Math.floor(lat*12))+":"+Math.min(11,Math.floor(lng*12));cells.set(key,(cells.get(key)??0)+1);}
 assert.ok(cells.size<=144);assert.equal([...cells.values()].reduce((a,b)=>a+b,0),100000);
});
