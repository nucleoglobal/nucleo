import {execFileSync} from "node:child_process";
import {readFileSync,writeFileSync,existsSync} from "node:fs";
import {resolve} from "node:path";
const targets=["apps/web/.env.local","apps/control/.env.local"].map(path=>resolve(path));
try {
  const output=execFileSync("npx",["--no-install","supabase","status","-o","env","--override-name","api.url=NEXT_PUBLIC_SUPABASE_URL","--override-name","auth.publishable_key=NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY"],{encoding:"utf8",stdio:["ignore","pipe","pipe"],env:{...process.env,SUPABASE_TELEMETRY_DISABLED:"1"}});
  const parsed=Object.fromEntries(output.split(/\r?\n/).map(line=>line.match(/^([A-Z_]+)=(?:"([^"]*)"|([^\s]+))$/)).filter(Boolean).map(m=>[m[1],m[2]??m[3]]));
  const url=parsed.NEXT_PUBLIC_SUPABASE_URL??parsed.API_URL;
  const key=parsed.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY??parsed.PUBLISHABLE_KEY;
  if(!url||!/^http:\/\/(127\.0\.0\.1|localhost):54321\/?$/.test(url)||!key||!/^sb_publishable_[A-Za-z0-9_-]+$/.test(key)) throw new Error("A API local e a chave publicável não foram encontradas.");
  for(const target of targets){
  const previous=existsSync(target)?readFileSync(target,"utf8"):"";
  const kept=previous.split(/\r?\n/).filter(l=>!/^NEXT_PUBLIC_SUPABASE_(URL|PUBLISHABLE_KEY)=/.test(l)).join("\n").trimEnd();
  writeFileSync(target,(kept?kept+"\n":"")+`NEXT_PUBLIC_SUPABASE_URL=${url}\nNEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=${key}\n`,{mode:0o600});
  }
  console.log("Núcleo: configuração local de autenticação concluída.");
} catch {
  console.error("Núcleo: não foi possível configurar a autenticação. Confira se o Supabase local está ativo. Nenhuma chave foi exibida.");
  process.exitCode=1;
}
