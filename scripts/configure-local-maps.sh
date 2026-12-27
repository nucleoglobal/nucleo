#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Install verified npm distribution locally; never load executable code from CDN at runtime.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
npm pack leaflet@1.9.4 --pack-destination "$tmp" --silent
tar -xzf "$tmp/leaflet-1.9.4.tgz" -C "$tmp"
# Official Leaflet 1.9.4 release integrity values.
node --input-type=module -e 'import fs from "node:fs";import crypto from "node:crypto";for(const [f,expected] of [["leaflet.js","20nQCchB9co0qIjJZRGuk2/Z9VM+kNiyxNV1lvTlZBo="],["leaflet.css","p4NxAoJBhIIN+hmNHrzRCf9tD/miZyoHS5obTRR9BMY="]]){if(crypto.createHash("sha256").update(fs.readFileSync(process.argv[1]+"/"+f)).digest("base64")!==expected)throw Error("Integridade do Leaflet inválida");}' "$tmp/package/dist"
mkdir -p apps/web/public/vendor/leaflet
cp "$tmp/package/dist/leaflet.js" "$tmp/package/dist/leaflet.css" apps/web/public/vendor/leaflet/
cp -R "$tmp/package/dist/images" apps/web/public/vendor/leaflet/
for license in "$tmp/package/LICENSE" "$tmp/package/LICENSE.txt" "$tmp/package/LICENSE.md"; do if [[ -f "$license" ]]; then cp "$license" apps/web/public/vendor/leaflet/; break; fi; done
read -r -s -p "Chave pública MapTiler (Enter para manter a atual): " KEY
printf '\n'
if [[ -n "$KEY" ]]; then
 if [[ ! "$KEY" =~ ^[A-Za-z0-9_-]{8,120}$ ]]; then echo "Chave inválida."; exit 1; fi
 KEY="$KEY" node --input-type=module -e 'import fs from "node:fs";const p="apps/web/.env.local";let s=fs.existsSync(p)?fs.readFileSync(p,"utf8"):"";s=s.split("\n").filter(l=>!l.startsWith("NUCLEO_MAPTILER_PUBLIC_KEY=")).join("\n");fs.writeFileSync(p,s.trimEnd()+"\nNUCLEO_MAPTILER_PUBLIC_KEY="+process.env.KEY+"\n",{mode:0o600});'
fi
echo "Leaflet instalado. Reinicie apenas o servidor web para carregar a configuração."
