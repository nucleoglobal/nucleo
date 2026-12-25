#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Unique disposable project; no existing project's containers/volumes touched.
project="nucleo-dbtest-$(date +%s)-$$"
compose=(docker compose -f compose.db-test.yml -p "$project")
cleanup() { "${compose[@]}" down --volumes --remove-orphans >/dev/null 2>&1 || true; }
trap cleanup EXIT
docker info >/dev/null
"${compose[@]}" up -d --wait --wait-timeout 120
sql() { "${compose[@]}" exec -T db psql -X -v ON_ERROR_STOP=1 -U postgres -d nucleo_test < "$1"; }
sql supabase/tests/00_local_auth_contract.sql
sql supabase/migrations/20261225000100_identity_organizations.sql
sql supabase/tests/01_tenant_isolation.sql
printf '\nNucleo: testes SQL concluídos com sucesso. Banco descartável será removido.\n'
