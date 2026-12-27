import test from "node:test";
import assert from "node:assert/strict";
import sharp from "sharp";
import {sanitizePhoto,maxProcessedBytes,inventoryThumbnail} from "../../apps/web/src/lib/photo-processing.ts";
test("private image is decoded, resized and regenerated without EXIF",async()=>{
 const input=await sharp({create:{width:3000,height:1200,channels:3,background:"#777"}}).jpeg().withMetadata().toBuffer();
 const output=await sanitizePhoto(input);
 const meta=await sharp(output).metadata();
 assert.equal(meta.format,"webp");assert.equal(meta.width,2400);assert.equal(meta.exif,undefined);assert.ok(output.length<=maxProcessedBytes);
});
test("invalid image container is rejected",async()=>{
 await assert.rejects(sanitizePhoto(Uint8Array.from([255,216,255,0,0,0])));
});

test("inventory thumbnail is lightweight WebP and strips metadata",async()=>{
 const input=await sharp({create:{width:1800,height:1200,channels:3,background:"#777"}}).jpeg().withMetadata().toBuffer();
 const output=await inventoryThumbnail(input);
 const meta=await sharp(output).metadata();
 assert.equal(meta.width,400);assert.equal(meta.height,300);assert.equal(meta.format,"webp");
 assert.equal(meta.exif,undefined);assert.ok(output.byteLength<input.byteLength);
 await assert.rejects(inventoryThumbnail(Uint8Array.from([255,216,255,0,0,0])));
});
