export const maxSiteVideoBytes=25*1024*1024;
export const maxSiteVideoSeconds=60;
type Atom={type:string;start:number;end:number};
function atoms(bytes:Uint8Array,start=0,end=bytes.length):Atom[]{const items:Atom[]=[],view=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);let at=start;while(at<end){if(items.length>10000||end-at<8)throw Error("Invalid MP4");let size=view.getUint32(at),header=8;const type=String.fromCharCode(...bytes.subarray(at+4,at+8));if(size===1){if(end-at<16)throw Error("Invalid MP4");const large=view.getBigUint64(at+8);if(large>BigInt(end-at))throw Error("Invalid MP4");size=Number(large);header=16;}else if(size===0)size=end-at;if(size<header||at+size>end)throw Error("Invalid MP4");items.push({type,start:at+header,end:at+size});at+=size;}return items;}
export function validateSiteVideo(bytes:Uint8Array){
 if(bytes.byteLength<32||bytes.byteLength>maxSiteVideoBytes)throw Error("Invalid size");
 const list=atoms(bytes),ftyp=list[0],moov=list.find(x=>x.type==="moov"),mdat=list.find(x=>x.type==="mdat");
 if(ftyp?.type!=="ftyp"||!moov||!mdat||mdat.end<=mdat.start||ftyp.end-ftyp.start<8||list.filter(x=>x.type==="moov").length!==1||list.some(x=>x.type==="moof"))throw Error("Invalid MP4");
 const children=atoms(bytes,moov.start,moov.end),mvhd=children.find(x=>x.type==="mvhd");if(!mvhd)throw Error("Missing duration");
 const v=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength),version=bytes[mvhd.start];if(version!==0&&version!==1)throw Error("Invalid duration");const offset=mvhd.start+(version===1?20:12);if(offset+(version===1?12:8)>mvhd.end)throw Error("Invalid duration");const scale=v.getUint32(offset),duration=version===1?Number(v.getBigUint64(offset+4)):v.getUint32(offset+4);if(!scale||!duration||duration/scale>maxSiteVideoSeconds)throw Error("Video must be up to 60 seconds");
 const child=(a:Atom,name:string)=>atoms(bytes,a.start,a.end).find(x=>x.type===name);
 let video=false;
 for(const track of children.filter(x=>x.type==="trak")){const mdia=child(track,"mdia"),hdlr=mdia&&child(mdia,"hdlr");if(!mdia||!hdlr||hdlr.end-hdlr.start<12)throw Error("Invalid track");const kind=String.fromCharCode(...bytes.subarray(hdlr.start+8,hdlr.start+12));if(kind!=="vide")continue;const minf=child(mdia,"minf"),stbl=minf&&child(minf,"stbl"),stsd=stbl&&child(stbl,"stsd");if(!stsd||stsd.end-stsd.start<16)throw Error("Invalid codec");const entries=atoms(bytes,stsd.start+8,stsd.end);if(!entries.length||entries.some(x=>!['avc1','avc3'].includes(x.type)))throw Error("Use MP4 H.264");video=true;}
 if(!video)throw Error("No video track");return {duration:duration/scale};
}
