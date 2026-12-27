import test from "node:test";
import assert from "node:assert/strict";
import {notificationHref,validNotificationKey,validNotificationFilter} from "../../apps/web/src/lib/notifications.ts";
const id="30000000-0000-4000-8000-000000000211";
test("notification routes use fixed internal destinations and validated identifiers",()=>{
 const href=notificationHref(id,{target_kind:"lead",target_id:id});
 assert.equal(href,"/painel?org="+id+"&tab=crm&crmLead="+id);
 assert.equal(notificationHref(id,{target_kind:"property",target_id:id}),"/painel/imoveis/"+id);
 assert.equal(notificationHref(id,{target_kind:"price",target_id:id}),"/painel?org="+id+"&tab=inventory&noticePrice="+id);
 assert.equal(notificationHref(id,{target_kind:"unknown",target_id:id}),null);
 assert.equal(notificationHref(id,{target_kind:"lead",target_id:"https://example.test"}),null);
});
test("notification keys support workflow states without accepting arbitrary keys",()=>{
 assert.ok(validNotificationKey("release:"+id+":pending_internal"));
 assert.ok(validNotificationKey("lead-return:"+id+":1234567890"));
 assert.ok(!validNotificationKey("release:"+"-".repeat(36)));
 assert.ok(!validNotificationKey("release:"+id+":/bad"));
 assert.ok(validNotificationFilter("pending"));
 assert.ok(!validNotificationFilter("__proto__"));
});
