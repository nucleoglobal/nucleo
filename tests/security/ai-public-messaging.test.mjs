import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
const read=(relative)=>readFileSync(new URL("../../apps/web/src/app/"+relative,import.meta.url),"utf8");
test("public and professional screens never expose the AI provider configuration state",()=>{
 for(const file of ["portal.tsx","painel/page.tsx","painel/panel-ui.tsx","painel/flow/flow-ui.tsx","painel/sites/sites-ui.tsx"]){
  const content=read(file);
  assert.doesNotMatch(content,/aiConfigured|FLOW_OPENAI|provedor de IA|IA ainda não conectada|sem inteligência artificial conectada/i,file);
 }
});
test("AI operational errors stay server-side and return neutral messages",()=>{
 for(const file of ["painel/flow/actions.ts","painel/sites/actions.ts"]){
  const content=read(file);
  assert.match(content,/"use server"/);
  assert.match(content,/invokeFlow\(/);
  assert.doesNotMatch(content,/message:"[^"]*(?:provedor de IA|API key|OpenAI|não está conectado)/i,file);

 }
});

test("provider key and transport are isolated in the server gateway",()=>{
 const gateway=readFileSync(new URL("../../apps/web/src/lib/flow-engine.ts",import.meta.url),"utf8");
 assert.match(gateway,/console\.warn\("\[Flow:/);
 assert.match(gateway,/Não foi possível gerar a proposta agora/);
 assert.match(gateway,/nucleo_flow_engine_reserve/);
 assert.match(gateway,/nucleo_flow_engine_settle/);
 for(const file of ["painel/flow/actions.ts","painel/sites/actions.ts"])assert.doesNotMatch(read(file),/FLOW_OPENAI_API_KEY|api\.openai\.com/);
});
