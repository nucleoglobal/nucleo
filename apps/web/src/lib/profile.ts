export const profilePhotoBucket="nucleo-profile-photos";
export const maxProfileUpload=5*1024*1024;
export const maxProfilePhoto=1024*1024;
export const profilePhotoPath=(userId:string)=>userId+"/avatar.webp";
export type ProfileNameState="pending"|"approved"|"rejected"|"cancelled";
export type ProfileNameStatus={name:string;requires_review:boolean;has_photo:boolean;request:null|{id:string;name:string;state:ProfileNameState;created_at:string}};
export type ProfileNameReview={id:string;current_name:string;new_name:string;state:ProfileNameState;created_at:string;can_decide:boolean};
export function validProfileName(value:unknown):value is string{
 return typeof value==="string"&&[...value.trim()].length>=2&&[...value.trim()].length<=120&&!/[\x00-\x1f\x7f-\x9f]/.test(value);
}
export function profileInitials(name:string){return name.trim().split(/\s+/).filter(Boolean).slice(0,2).map(s=>[...s][0]?.toUpperCase()??"").join("")||"N";}
