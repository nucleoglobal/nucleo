import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
const read=path=>readFileSync(new URL("../../"+path,import.meta.url),"utf8");
test("Control uses a separate workspace, port and named cookie",()=>{
 const root=JSON.parse(read("package.json"));
 assert.ok(root.workspaces.includes("apps/control"));
 const admin=JSON.parse(read("apps/control/package.json"));
 assert.match(admin.scripts.dev,/--port 3001/);
 assert.match(read("apps/control/src/lib/auth.ts"),/nucleo-control-session/);
 assert.match(read("apps/web/src/app/admin/page.tsx"),/notFound\(\)/);
});
test("Control has no signup route, uses only publishable authentication settings",()=>{
 const auth=read("apps/control/src/lib/auth.ts");
 assert.match(auth,/NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY/);
 assert.doesNotMatch(auth,/SERVICE_ROLE|SECRET_KEY/);
 assert.doesNotMatch(read("apps/control/src/app/actions.ts"),/signUp\(/);
});
