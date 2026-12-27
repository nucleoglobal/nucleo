import test from "node:test";
import assert from "node:assert/strict";
import sharp from "sharp";
import {validProfileName,profileInitials,profilePhotoPath} from "../../apps/web/src/lib/profile.ts";
import {sanitizeProfilePhoto} from "../../apps/web/src/lib/photo-processing.ts";
import {notificationHref} from "../../apps/web/src/lib/notifications.ts";
test("profile names validate length and control characters while preserving accents",()=>{
 assert.ok(validProfileName("João da Silva"));
 assert.ok(!validProfileName("A"));
 assert.ok(!validProfileName("AA\nBB"));
 assert.ok(!validProfileName("a".repeat(121)));
 assert.equal(profileInitials(" Joana Silva "), "JS");
 assert.equal(profilePhotoPath("user"),"user/avatar.webp");
});
test("avatar is square, metadata-free WebP and rejects non-images",async()=>{
 const input=await sharp({create:{width:1200,height:800,channels:3,background:"#786"}}).jpeg().withMetadata().toBuffer();
 const output=await sanitizeProfilePhoto(input);
 const meta=await sharp(output).metadata();
 assert.equal(meta.format,"webp");assert.equal(meta.width,512);assert.equal(meta.height,512);assert.equal(meta.exif,undefined);assert.ok(output.byteLength<=1024*1024);
 await assert.rejects(sanitizeProfilePhoto(Uint8Array.from([1,2,3])));
});
test("name notification has a fixed scoped review destination",()=>{
 const id="30000000-0000-4000-8000-000000000211";
 assert.equal(notificationHref(id,{target_kind:"profile_review",target_id:id}),"/conta/revisao?org="+id+"&request="+id);
 assert.equal(notificationHref(id,{target_kind:"profile_account",target_id:id}),"/conta");
});
