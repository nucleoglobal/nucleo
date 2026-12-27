import {parseBrazilianDecimal} from "./number-format.ts";
import {readCondominiumAmenities,readCondominiumOther,type CondominiumStatus} from "./condominium.ts";
import {parseBRL} from "./panel.ts";
export const states=["AC","AL","AP","AM","BA","CE","DF","ES","GO","MA","MT","MS","MG","PA","PB","PR","PE","PI","RJ","RN","RS","RO","RR","SC","SP","SE","TO"] as const;
export const maxPhotosPerListing=25;
export const photoSlots=Array.from({length:maxPhotosPerListing},(_,i)=>String(i+1).padStart(2,"0"));
export const photoBucket="nucleo-draft-photos";
export type IntakeDetails={revision:number;street:string;street_number:string;complement:string;neighborhood:string;city:string;uf:string;postal_code:string|null;area_m2:number|null;bedrooms:number|null;suites:number|null;bathrooms:number|null;parking:number|null;condo_cents:number|null;iptu_annual_cents:number|null;description:string;features:string;total_area_m2:number|null;building_name:string|null;condo_status?:CondominiumStatus|null;condo_amenities?:string[];condo_other?:string;floor:number|null;furnishing:string|null;condition:string|null;occupancy:string|null};
export type Intake={id:string;reference_code?:string;title:string;organization_id:string;category:string;purpose:string;price_cents:number;can_edit:boolean;details:IntakeDetails|null};
export function parseIntake(form:FormData){
 const val=(key:string)=>String(form.get(key)??"").trim();
 const required:Record<string,[number,number]>={street:[2,200],street_number:[1,30],neighborhood:[2,120],city:[2,120]};
 const result:Record<string,string|number|null|string[]>={};
 for(const [k,[min,max]] of Object.entries(required)){const value=val(k);if(value.length<min||value.length>max)return null;result[k]=value;}
 for(const [k,max] of [["complement",100],["description",10000],["features",2000]] as const){const value=val(k);if(value.length>max)return null;result[k]=value;}
 const uf=val("uf");if(!states.some(s=>s===uf))return null;result.uf=uf;
 const zip=val("postal_code").replace("-","");if(zip&&!/^\d{8}$/.test(zip))return null;result.postal_code=zip||null;
 for(const key of ["area_m2","total_area_m2"]){const area=val(key);const areaNumber=parseBrazilianDecimal(area);if(area&&(areaNumber===null||areaNumber<=0||areaNumber>1000000000))return null;result[key]=area?areaNumber:null;}
 const building=val("building_name");if(building.length>160)return null;result.building_name=building||null;
 const status=val("condo_status"),amenities=readCondominiumAmenities(form),other=readCondominiumOther(form);
 if(!amenities||other===null||(status&&!["yes","no","unknown"].includes(status))||(status==="yes"&&!building)||(status&&status!=="yes"&&(amenities.length||building||other))||(!status&&(amenities.length||other)))return null;
 if(status){result.condo_status=status;result.condo_amenities=amenities;result.condo_other=other;}

 const floor=val("floor");if(floor&&(!/^-?\d{1,3}$/.test(floor)||Number(floor)<-20||Number(floor)>300))return null;result.floor=floor?Number(floor):null;
 for(const [key,allowed] of Object.entries({furnishing:["none","partial","full"],condition:["new","good","renovation","under_construction"],occupancy:["vacant","occupied","rented"]})){const v=val(key);if(v&&!allowed.includes(v))return null;result[key]=v||null;}
 for(const k of ["bedrooms","suites","bathrooms","parking"]){const value=val(k);if(value&&(!/^\d{1,3}$/.test(value)||Number(value)>100))return null;result[k]=value?Number(value):null;}
 if(typeof result.suites==="number"&&typeof result.bedrooms==="number"&&result.suites>result.bedrooms)return null;
 for(const k of ["condo_cents","iptu_annual_cents"]){const value=val(k);const cents=/^0(?:,0{1,2})?$/.test(value)?0:parseBRL(value);if(value&&cents===null)return null;result[k]=value?cents:null;}
 return result;
}
export function photoSignature(bytes:Uint8Array,mime:string){
 if(mime==="image/jpeg")return bytes.length>=3&&bytes[0]===255&&bytes[1]===216&&bytes[2]===255;
 if(mime==="image/png")return bytes.length>=8&&[137,80,78,71,13,10,26,10].every((v,i)=>bytes[i]===v);
 if(mime==="image/webp")return bytes.length>=12&&String.fromCharCode(...bytes.slice(0,4))==="RIFF"&&String.fromCharCode(...bytes.slice(8,12))==="WEBP";
 return false;
}
