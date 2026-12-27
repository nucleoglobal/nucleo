#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Unique disposable project; no existing project's containers/volumes touched.
project="nucleo-dbtest-$(date +%s)-$$"
compose=(docker compose -f compose.db-test.yml -p "$project")
log="$(mktemp -t nucleo-dbtest.XXXXXXXX)"
cleanup() {
  "${compose[@]}" down --volumes --remove-orphans >/dev/null 2>&1 || true
  rm -f "$log"
}
trap cleanup EXIT
if ! docker info >/dev/null; then
  printf '\nFALHA: Docker indisponível. Nenhum teste SQL foi executado.\n' >&2
  exit 1
fi
"${compose[@]}" up -d --wait --wait-timeout 120
migrations=0
tests=0
sql() {
  local file="$1"
  if "${compose[@]}" exec -T db psql -X -v ON_ERROR_STOP=1 -U postgres -d nucleo_test < "$file" > "$log" 2>&1; then
    printf 'OK: %s\n' "$file"
    grep 'PASS:' "$log" || true
  else
    cat "$log" >&2
    printf '\nFALHA SQL: %s\nMigrações aprovadas: %d | Testes aprovados: %d\n' "$file" "$migrations" "$tests" >&2
    printf 'Validação interrompida. Não aplique as migrações pendentes até corrigir a falha.\n' >&2
    return 1
  fi
}
sql supabase/tests/00_local_auth_contract.sql
for migration in supabase/migrations/*.sql; do
  sql "$migration"
  migrations=$((migrations+1))
done
for test_file in supabase/tests/[0-9][0-9]_*.sql; do
  [[ "$test_file" == supabase/tests/00_* ]] && continue
  sql "$test_file"
  tests=$((tests+1))
done
printf '\nNucleo: validação SQL concluída com sucesso. %d migrações, %d suítes aprovadas. Banco descartável será removido.\n' "$migrations" "$tests"
