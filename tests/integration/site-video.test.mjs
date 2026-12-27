import test from "node:test";
import assert from "node:assert/strict";
import {validateSiteVideo,maxSiteVideoBytes} from "../../apps/web/src/lib/site-video.ts";
import {siteVideoPreset} from "../../apps/web/src/lib/site-video-presets.ts";
const box=(name,...body)=>{const payload=Buffer.concat(body);const head=Buffer.alloc(8);head.writeUInt32BE(payload.length+8);head.write(name,4);return Buffer.concat([head,payload]);};
const fixture=(seconds=10,codec="avc1",kind="vide")=>{
 const mvhd=Buffer.alloc(20);mvhd.writeUInt32BE(1000,12);mvhd.writeUInt32BE(seconds*1000,16);
 const hdlr=Buffer.alloc(12);hdlr.write(kind,8);
 const stsd=Buffer.alloc(8);stsd.writeUInt32BE(1,4);
 return Buffer.concat([box("ftyp",Buffer.from("mp420000")),box("moov",box("mvhd",mvhd),box("trak",box("mdia",box("hdlr",hdlr),box("minf",box("stbl",box("stsd",stsd,box(codec))))))),box("mdat",Buffer.from("data"))]);
};
test("cover video accepts bounded H.264 MP4 containers",()=>assert.deepEqual(validateSiteVideo(fixture()),{duration:10}));
test("cover video rejects overlong, unsupported, audio-only and malformed input",()=>{
 for(const data of [fixture(61),fixture(10,"hvc1"),fixture(10,"avc1","soun"),fixture().subarray(0,40),Buffer.alloc(maxSiteVideoBytes+1)])assert.throws(()=>validateSiteVideo(data));
});
test("preset selection only accepts a reviewed identifier",()=>{
 assert.equal(siteVideoPreset("architecture")?.id,"architecture");assert.equal(siteVideoPreset("../.env"),null);assert.equal(siteVideoPreset(null),null);
});

import {readFileSync} from "node:fs";
import {siteVideoPresets} from "../../apps/web/src/lib/site-video-presets.ts";
test("gallery ships actual silent H.264 videos with a maximum of five options",()=>{
 assert.ok(siteVideoPresets.length>0&&siteVideoPresets.length<=5);
 for(const p of siteVideoPresets){
  const file=readFileSync(new URL("../../apps/web/public/site-videos/"+p.id+".mp4",import.meta.url));
  const info=validateSiteVideo(file);
  assert.ok(info.duration>=5&&info.duration<=25,p.id);
  assert.ok(Math.abs(info.duration-p.duration)<1,p.id);
  assert.equal(file.includes(Buffer.from("soun")),false,p.id+" must be silent");
  assert.ok(file.length<10*1024*1024,p.id);
 }
});

test("public video hero loops silently without an overlaid pause button",()=>{
 const hero=readFileSync(new URL("../../apps/web/src/app/demonstracao/sites/site-hero-video.tsx",import.meta.url),"utf8");
 assert.match(hero,/autoPlay muted loop playsInline/);
 assert.doesNotMatch(hero,/<button|\bcontrols\b|site-video-toggle/);
 assert.match(hero,/prefers-reduced-motion/);
 assert.match(hero,/saveData/);
});
