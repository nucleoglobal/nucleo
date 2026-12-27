import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
const read=p=>readFileSync(new URL("../../"+p,import.meta.url),"utf8");
test("site cover remains private, versioned, and served only through an authorized path",()=>{
 const sql=read("supabase/migrations/20261225003100_agency_site_covers.sql");
 assert.match(sql,/'nucleo-site-covers','nucleo-site-covers',false/);
 assert.match(sql,/new\.published_cover_id:=new\.draft_cover_id/);
 assert.match(sql,/nucleo\.site_manage\(s\.organization_id\)/);
 assert.match(sql,/where s\.published_cover_id=p_cover and s\.published is not null and nucleo\.site_is_live/);
 const route=read("apps/web/src/app/api/site-cover/[id]/route.ts");
 assert.match(route,/sanitizePhoto/);
 assert.match(route,/nucleo_site_cover_public_path/);
 assert.match(route,/nucleo_site_cover_draft_path/);
 assert.doesNotMatch(route,/getPublicUrl/);
});

import {siteCoverPreset,siteCoverPresets} from "../../apps/web/src/lib/site-cover-presets.ts";
test("site logos are separate private versioned assets",()=>{
 const sql=read("supabase/migrations/20261225004500_agency_site_logos.sql");
 assert.match(sql,/'nucleo-site-logos','nucleo-site-logos',false/);
 assert.match(sql,/new\.published_logo_id:=new\.draft_logo_id/);
 assert.match(sql,/nucleo\.site_manage\(s\.organization_id\)/);
 assert.match(sql,/s\.published_logo_id=p_logo and s\.published is not null and nucleo\.site_is_live/);
 const route=read("apps/web/src/app/api/site-logo/[id]/route.ts");
 assert.match(route,/sanitizeSiteLogo/);
 assert.match(route,/nucleo_site_logo_public_path/);
 assert.match(route,/nucleo_site_logo_draft_path/);
 assert.doesNotMatch(route,/getPublicUrl/);
});
test("cover gallery uses a fixed allowlist of ten curated assets",()=>{
 assert.equal(siteCoverPresets.length,10);
 assert.equal(new Set(siteCoverPresets.map(p=>p.file)).size,10);
 assert.equal(siteCoverPreset("../secret"),null);
 assert.equal(siteCoverPreset("https://example.com/file"),null);
 assert.equal(siteCoverPreset("01")?.file,"01.webp");
 assert.match(read("apps/web/src/app/painel/sites/cover-actions.ts"),/siteCoverPreset\(presetId\)/);
});

test("all gallery files are bundled as optimized WebP landscape assets",async()=>{
 const sharp=(await import("sharp")).default;
 for(const p of siteCoverPresets){
  const image=readFileSync(new URL("../../apps/web/public/site-covers/"+p.file,import.meta.url));
  assert.ok(image.byteLength<1024*1024);
  const meta=await sharp(image).metadata();
  assert.equal(meta.format,"webp");assert.ok(meta.width>=1400);assert.ok(meta.width/meta.height>1.7);
 }
});
