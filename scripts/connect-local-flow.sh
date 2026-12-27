#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ! -f apps/web/.env.local ]]; then
  printf 'Configure primeiro o ambiente local do Núcleo.\n' >&2
  exit 1
fi
printf 'Cole a chave da API OpenAI (a digitação fica oculta): ' >&2
IFS= read -r -s api_key </dev/tty
printf '\n' >&2
if [[ ! "$api_key" =~ ^sk-[a-zA-Z0-9_-]+$ ]]; then
  printf 'Chave inválida. Não foi feita nenhuma alteração.\n' >&2
  exit 1
fi
NUCLEO_INPUT_KEY="$api_key" node --input-type=module <<'JS'
import {readFileSync,writeFileSync,renameSync,chmodSync,unlinkSync} from "node:fs";
const target="apps/web/.env.local", tmp=target+".flow-"+process.pid;
const key=process.env.NUCLEO_INPUT_KEY;
const original=readFileSync(target,"utf8");
if(!/^NEXT_PUBLIC_SUPABASE_URL=http:\/\/(localhost|127\.0\.0\.1):54321\/?\s*$/m.test(original))throw new Error("Ambiente não local");
const values={FLOW_OPENAI_API_KEY:key,FLOW_DESCRIPTION_MODEL:"gpt-6-luna",FLOW_DESCRIPTION_INPUT_USD_PER_MILLION:"0.10",FLOW_DESCRIPTION_OUTPUT_USD_PER_MILLION:"0.50"};
const kept=original.split(/\r?\n/).filter(line=>!Object.keys(values).some(k=>new RegExp("^\\s*(?:export\\s+)?"+k+"\\s*=").test(line))).join("\n").trimEnd();
try{
 writeFileSync(tmp,kept+"\n"+Object.entries(values).map(([k,v])=>k+"="+v).join("\n")+"\n",{mode:0o600,flag:"wx"});
 renameSync(tmp,target);chmodSync(target,0o600);
}catch(e){try{unlinkSync(tmp);}catch{}throw e;}
console.log("Flow: credencial salva localmente, modelo econômico de descrição configurado. Reinicie o servidor web. Nenhuma chave foi exibida.");
JS
unset api_key
