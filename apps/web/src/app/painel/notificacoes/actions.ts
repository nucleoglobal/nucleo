"use server";
import {authClient} from "../../../lib/auth/server";
import {isUuid} from "../../../lib/panel";
import {validNotificationFilter,validNotificationKey,type NotificationFilter,type NotificationResult} from "../../../lib/notifications";
async function verified(){const c=await authClient();if(!c)return null;const {data:{user},error}=await c.auth.getUser();return error||!user?.email_confirmed_at?null:c;}
export async function loadNotifications(org:string,filter:NotificationFilter,page:number):Promise<NotificationResult|null>{
 if(!isUuid(org)||!validNotificationFilter(filter)||!Number.isSafeInteger(page)||page<1||page>1000000)return null;
 const c=await verified();if(!c)return null;
 const r=await c.rpc("nucleo_notifications",{p_org:org,p_filter:filter,p_page:page});return r.error?null:r.data as NotificationResult;
}
export async function markNotification(org:string,key:string|null):Promise<boolean>{
 if(!isUuid(org)||(key!==null&&!validNotificationKey(key)))return false;
 const c=await verified();if(!c)return false;
 const r=await c.rpc("nucleo_notification_read",{p_org:org,p_key:key});return !r.error;
}
