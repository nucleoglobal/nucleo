import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
const read=path=>readFileSync(new URL("../../"+path,import.meta.url),"utf8");
test("public photo route uses only a server-side credential, an eligible object and re-encoded bytes",()=>{
 const route=read("apps/web/src/app/api/public-photo/[id]/route.ts");
 assert.match(route,/process\.env\.SUPABASE_MEDIA_SERVICE_ROLE_KEY/);
 assert.doesNotMatch(route,/NEXT_PUBLIC_[A-Z_]*(?:SERVICE_ROLE|SECRET)/);
 assert.equal((route.match(/rpc\("nucleo_public_photo_path"/g)??[]).length,2);
 assert.match(route,/sanitizePhoto\(new Uint8Array/);
 assert.match(route,/Cache-Control":"no-store"/);
 assert.doesNotMatch(route,/getPublicUrl|createSignedUrl/);
});
test("public content migration does not grant public access to media paths or private tables",()=>{
 const sql=read("supabase/migrations/20261225001300_public_content_and_moderation.sql");
 assert.match(sql,/revoke all on function public\.nucleo_public_photo_path\(uuid\) from public,anon,authenticated/);
 assert.match(sql,/grant execute on function public\.nucleo_public_photo_path\(uuid\) to service_role/);
 assert.match(sql,/revoke all on nucleo\.public_photo_assets from public,anon,authenticated/);
 assert.match(sql,/if not nucleo\.is_platform_reviewer\(\)/);
});
