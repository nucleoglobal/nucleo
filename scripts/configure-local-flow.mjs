import {randomBytes} from "node:crypto";
import {execFileSync} from "node:child_process";
import {readFileSync,writeFileSync,existsSync,chmodSync} from "node:fs";
import {resolve} from "node:path";
try{
 const output=execFileSync("npx",["--no-install","supabase","status","-o","env"],{encoding:"utf8",stdio:["ignore","pipe","pipe"],env:{...process.env,SUPABASE_TELEMETRY_DISABLED:"1"}});
 const parsed=Object.fromEntries(output.split(/\r?\n/).map(line=>line.match(/^([A-Z_]+)=(?:"([^"]*)"|([^\s]+))$/)).filter(Boolean).map(m=>[m[1],m[2]??m[3]]));
 const url=parsed.API_URL, key=parsed.SERVICE_ROLE_KEY??parsed.SECRET_KEY;
 if(!url||!/^http:\/\/(127\.0\.0\.1|localhost):54321\/?$/.test(url)||!key||!(/^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/.test(key)||/^sb_secret_[A-Za-z0-9_-]+$/.test(key)))throw new Error("Local Flow credential unavailable");
 const target=resolve("apps/web/.env.local"),previous=existsSync(target)?readFileSync(target,"utf8"):"";
 const configuredUrl=previous.split(/\r?\n/).find(l=>l.startsWith("NEXT_PUBLIC_SUPABASE_URL="))?.split("=").slice(1).join("=");
 if(!configuredUrl||!/^http:\/\/(127\.0\.0\.1|localhost):54321\/?$/.test(configuredUrl))throw new Error("Not a local workspace");
 const kept=previous.split(/\r?\n/).filter(l=>!/^SUPABASE_FLOW_SERVICE_ROLE_KEY=/.test(l)).join("\n").trimEnd();
 const signing=/^FLOW_SEARCH_SIGNING_SECRET=[a-f0-9]{64,128}$/mi.test(kept)?"":"\nFLOW_SEARCH_SIGNING_SECRET="+randomBytes(32).toString("hex");
 writeFileSync(target,kept+"\nSUPABASE_FLOW_SERVICE_ROLE_KEY="+key+signing+"\n",{mode:0o600});chmodSync(target,0o600);
 console.log("Núcleo: credencial local do motor Flow configurada. Nenhuma chave foi exibida.");
}catch{console.error("Núcleo: não foi possível configurar o motor Flow local. Confira o Supabase e a autenticação local.");process.exitCode=1;}
