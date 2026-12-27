"use client";
import {useActionState} from "react";
import {decideProfileName,type ProfileFeedback} from "../actions";
import type {ProfileNameReview} from "../../../lib/profile";
export function ReviewUI({org,request}:{org:string;request:ProfileNameReview}){
 const [feedback,action,pending]=useActionState(decideProfileName,{message:""} as ProfileFeedback);
 return <div className="profile-review"><div className="profile-review-names"><div><span>Nome atual</span><strong>{request.current_name}</strong></div><div><span>Nome solicitado</span><strong>{request.new_name}</strong></div></div>{request.can_decide&&!feedback.success?<form action={action}><input type="hidden" name="org" value={org}/><input type="hidden" name="id" value={request.id}/><div className="property-actions"><button className="panel-primary" type="submit" name="decision" value="approve" disabled={pending}>Aprovar alteração</button><button className="panel-secondary" type="submit" name="decision" value="reject" disabled={pending}>Recusar</button></div></form>:!feedback.success?<p className="auth-note">{request.state==="pending"?"Sua avaliação já foi registrada.":request.state==="approved"?"Alteração aprovada.":request.state==="rejected"?"Solicitação recusada.":"Solicitação cancelada."}</p>:null}{feedback.message&&<p className={"profile-feedback"+(feedback.success?" success":"")} role="status">{feedback.message}</p>}</div>;
}
