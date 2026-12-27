import {test} from "node:test";
import assert from "node:assert/strict";
import {readdirSync,readFileSync} from "node:fs";
test("effective public property projection preserves the selected photo rank and condominium fields",()=>{
 const dir=new URL("../../supabase/migrations/",import.meta.url);
 const definitions=readdirSync(dir).filter(f=>f.endsWith(".sql")).sort().flatMap(f=>{
  const sql=readFileSync(new URL(f,dir),"utf8");
  return [...sql.matchAll(/create (?:or replace )?function public\.nucleo_public_property\(p_group uuid,p_purpose text\)[\s\S]*?\$\$;/gi)].map(x=>x[0]);
 });
 assert.ok(definitions.length>0);
 const last=definitions.at(-1);
 assert.match(last,/jsonb_agg\(a\.photo_id order by a\.photo_rank,a\.slot,a\.photo_id\)/);
 assert.match(last,/'condo_amenities',condo_amenities/);
 assert.match(last,/'condo_other',condo_other/);
 assert.doesNotMatch(last,/'building_name',building_name/);
});
