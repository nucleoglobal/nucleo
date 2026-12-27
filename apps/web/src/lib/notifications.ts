export const notificationFilters={all:"Todas",unread:"Não lidas",pending:"Pendências"} as const;
export type NotificationFilter=keyof typeof notificationFilters;
export type NotificationTarget="lead"|"deal"|"finance_deal"|"commission"|"price"|"property"|"profile_review"|"profile_account";
export type NotificationItem={notification_key:string;category:"crm"|"deals"|"finance"|"inventory"|"profile";title:string;description:string;occurred_at:string;urgent:boolean;active:boolean;target_kind:NotificationTarget;target_id:string;is_read:boolean};
export type NotificationResult={unread:number;urgent:number;pending:number;total:number;items:NotificationItem[]};
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export function notificationHref(org:string,item:Pick<NotificationItem,"target_kind"|"target_id">){
 if(!uuid.test(org)||!uuid.test(item.target_id))return null;
 const p=new URLSearchParams({org});
 switch(item.target_kind){
  case "lead":p.set("tab","crm");p.set("crmLead",item.target_id);break;
  case "deal":p.set("tab","deals");p.set("dealId",item.target_id);break;
  case "finance_deal":p.set("tab","finance");p.set("finView","organization");p.set("finDeal",item.target_id);break;
  case "commission":p.set("tab","finance");p.set("finView","mine");p.set("finAllocation",item.target_id);break;
  case "price":p.set("tab","inventory");p.set("noticePrice",item.target_id);break;
  case "profile_review":return "/conta/revisao?"+new URLSearchParams({org,request:item.target_id}).toString();
  case "profile_account":return "/conta";
  case "property":return "/painel/imoveis/"+item.target_id;
  default:return null;
 }
 return "/painel?"+p.toString();
}
export function validNotificationKey(x:unknown):x is string{return typeof x==="string"&&x.length<=160&&/^[a-z][a-z-]*:[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}(?::[a-z0-9_-]+)?$/i.test(x);}
export function validNotificationFilter(x:unknown):x is NotificationFilter{return typeof x==="string"&&Object.hasOwn(notificationFilters,x);}
