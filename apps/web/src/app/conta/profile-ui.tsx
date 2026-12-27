"use client";
import {NucleoIcon} from "../../../../../packages/ui/icons";
import {useActionState,useEffect,useRef,useState} from "react";
import {useRouter} from "next/navigation";
import {changeProfileName,cancelProfileName,saveProfilePhoto,removeProfilePhoto,type ProfileFeedback} from "./actions";
import {profileInitials,maxProfileUpload,type ProfileNameStatus} from "../../lib/profile";
import {FlowIcon} from "../painel/flow/flow-ui";
const empty:ProfileFeedback={message:""};
function Feedback({message,success}:{message:string;success?:boolean}){return message?<p className={"profile-feedback"+(success?" success":"")} role="status">{message}</p>:null;}
export function ProfileUI({profile}:{profile:ProfileNameStatus}){
 const router=useRouter();
 const [editing,setEditing]=useState(false),[name,setName]=useState(profile.name),[fileName,setFileName]=useState(""),[preview,setPreview]=useState<string|null>(null),[fileError,setFileError]=useState(""),[imageFailed,setImageFailed]=useState(false),[photoVersion,setPhotoVersion]=useState(0);
 const [nameFeedback,nameAction,namePending]=useActionState(changeProfileName,empty),[cancelFeedback,cancelAction,cancelPending]=useActionState(cancelProfileName,empty),[photoFeedback,photoAction,photoPending]=useActionState(saveProfilePhoto,empty),[removeFeedback,removeAction,removePending]=useActionState(removeProfilePhoto,empty);
 const input=useRef<HTMLInputElement>(null);
 useEffect(()=>{setName(profile.name);},[profile.name]);
 useEffect(()=>{if(nameFeedback.success){setEditing(false);router.refresh();}},[nameFeedback,router]);
 useEffect(()=>{if(cancelFeedback.success)router.refresh();},[cancelFeedback,router]);
 useEffect(()=>{if(photoFeedback.message||removeFeedback.success){setFileName("");setPreview(null);setImageFailed(false);if(photoFeedback.success||removeFeedback.success)setPhotoVersion(v=>v+1);if(input.current)input.current.value="";router.refresh();}},[photoFeedback,removeFeedback,router]);
 useEffect(()=>()=>{if(preview)URL.revokeObjectURL(preview);},[preview]);
 const pending=profile.request?.state==="pending";
 const photoSrc=preview??(profile.has_photo&&!imageFailed?"/conta/foto?v="+photoVersion:null);
 return <section className="profile-card" aria-label="Perfil pessoal">
  <div className="profile-avatar-row"><div className="profile-avatar">{photoSrc?<img src={photoSrc} alt="Foto do perfil" onError={()=>{if(preview)setPreview(null);else setImageFailed(true);}}/>:<span>{profileInitials(profile.name)}</span>}</div><div className="profile-avatar-copy"><h2>{profile.name}</h2><form action={photoAction} className="profile-photo-form"><input ref={input} type="file" name="photo" id="profile-photo" accept="image/jpeg,image/png,image/webp" className="profile-photo-input" onChange={e=>{const file=e.target.files?.[0];setFileError("");setFileName("");setPreview(null);if(!file)return;if(file.size>maxProfileUpload||!["image/jpeg","image/png","image/webp"].includes(file.type)){setFileError("Escolha JPG, PNG ou WebP de até 5 MB.");e.target.value="";return;}setFileName(file.name);setPreview(URL.createObjectURL(file));}}/><label className="panel-secondary profile-photo-label" htmlFor="profile-photo">{profile.has_photo?"Trocar foto":"Adicionar foto"}</label>{fileName&&<button className="panel-primary" disabled={photoPending}>{photoPending?"Salvando…":"Salvar foto"}</button>}</form>{profile.has_photo&&!fileName&&<form action={removeAction}><button className="profile-text-button" disabled={removePending}>{removePending?"Removendo…":"Remover foto"}</button></form>}{fileName&&<button type="button" className="profile-text-button" onClick={()=>{setFileName("");setPreview(null);if(input.current)input.current.value="";}}>Cancelar foto</button>}</div></div>
  {fileError&&<p role="alert" className="profile-feedback">{fileError}</p>}<Feedback {...photoFeedback}/><Feedback {...removeFeedback}/>
  <div className="profile-name-row"><div><span>Nome de exibição</span><strong>{profile.name}</strong></div>{!editing&&<button type="button" className="panel-secondary" onClick={()=>{setName(pending?profile.request!.name:profile.name);setEditing(true);}}><NucleoIcon name="edit" size={16}/>Alterar nome</button>}</div>
  {editing&&<form className="profile-name-form auth-form" action={nameAction}><label htmlFor="profile-name">Novo nome<input id="profile-name" name="name" value={name} onChange={e=>setName(e.target.value)} required minLength={2} maxLength={120} autoComplete="name"/></label>{profile.requires_review&&<p className="auth-note">A alteração será enviada ao gerente responsável.</p>}<div className="property-actions"><button className="panel-primary" disabled={namePending||name.trim()===profile.name||name.trim().length<2}>{namePending?"Enviando…":profile.requires_review?"Enviar para aprovação":"Salvar nome"}</button><button type="button" className="panel-secondary" onClick={()=>setEditing(false)} disabled={namePending}>Cancelar</button></div></form>}
  {pending&&<div className="profile-request"><FlowIcon name="clock" size={17}/><div><strong>Aguardando aprovação</strong><small>{profile.request!.name}</small></div><form action={cancelAction}><input type="hidden" name="id" value={profile.request!.id}/><button className="profile-text-button" disabled={cancelPending}>Cancelar solicitação</button></form></div>}
  {profile.request?.state==="rejected"&&<p className="profile-feedback">A última solicitação de nome foi recusada.</p>}<Feedback {...nameFeedback}/><Feedback {...cancelFeedback}/>
 </section>;
}
