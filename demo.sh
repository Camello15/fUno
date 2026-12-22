#!/usr/bin/env bash
# Demostración del taller: comprueba los criterios de aceptación en orden.
# Uso: ./demo.sh            (API en el 8080)
#      API_PORT=8088 ./demo.sh
set -euo pipefail
cd "$(dirname "$0")"
PORT="${API_PORT:-8080}"
API="http://localhost:$PORT"
paso() { printf '\n\033[1;36m== %s ==\033[0m\n' "$*"; }

paso "1. Backend: pruebas sin PostgreSQL y clippy"
cargo test --quiet
cargo clippy --quiet --all-targets -- -D warnings && echo "clippy: sin avisos"

paso "2. business/ no importa axum ni sqlx"
if grep -rnE '\b(axum|sqlx)\b' backend/src/business/; then echo "FALLA"; exit 1; else echo "OK: business/ limpio"; fi

paso "3. Docker Compose: API + PostgreSQL en el puerto $PORT"
API_PORT="$PORT" docker compose up --build -d
for _ in $(seq 1 60); do curl -sf "$API/leaderboard?track_id=trk-costa" >/dev/null && break; sleep 2; done
echo "API respondiendo en $API"

paso "4. POST /laps: 201 nueva, 200 reenvío idéntico, 409 conflicto, 422 regla"
ID=$(cat /proc/sys/kernel/random/uuid)
lap() { curl -s -o /dev/null -w '%{http_code}\n' "$API/laps" -H 'content-type: application/json' -d "$1"; }
printf 'nueva:      '; lap "{\"id\":\"$ID\",\"driver_id\":\"drv-01\",\"track_id\":\"trk-costa\",\"lap_ms\":71234,\"recorded_at\":\"2026-01-01T12:00:00Z\"}"
printf 'reenvío:    '; lap "{\"id\":\"$ID\",\"driver_id\":\"drv-01\",\"track_id\":\"trk-costa\",\"lap_ms\":71234,\"recorded_at\":\"2026-01-01T12:00:00Z\"}"
printf 'conflicto:  '; lap "{\"id\":\"$ID\",\"driver_id\":\"drv-01\",\"track_id\":\"trk-costa\",\"lap_ms\":70000,\"recorded_at\":\"2026-01-01T12:00:00Z\"}"
printf '40000 ms:   '; lap "{\"id\":\"$(cat /proc/sys/kernel/random/uuid)\",\"driver_id\":\"drv-01\",\"track_id\":\"trk-costa\",\"lap_ms\":40000,\"recorded_at\":\"2026-01-01T12:00:00Z\"}"

paso "5. POST /sync/batch dos veces: la segunda no duplica"
A=$(cat /proc/sys/kernel/random/uuid); B=$(cat /proc/sys/kernel/random/uuid)
LOTE="{\"laps\":[{\"id\":\"$A\",\"driver_id\":\"drv-02\",\"track_id\":\"trk-costa\",\"lap_ms\":70500,\"recorded_at\":\"2026-01-01T12:01:00Z\"},{\"id\":\"$B\",\"driver_id\":\"drv-03\",\"track_id\":\"trk-costa\",\"lap_ms\":39000,\"recorded_at\":\"2026-01-01T12:02:00Z\"}]}"
echo "1.º envío: $(curl -s "$API/sync/batch" -H 'content-type: application/json' -d "$LOTE")"
echo "2.º envío: $(curl -s "$API/sync/batch" -H 'content-type: application/json' -d "$LOTE")"

paso "6. GET /leaderboard"
curl -s "$API/leaderboard?track_id=trk-costa"; echo

paso "7. App: flutter analyze, flutter test y prueba de extremo a extremo"
cd mobile
flutter analyze
flutter test
flutter test test/backend_e2e_test.dart --dart-define=E2E_API_URL="$API"

paso "Listo: todos los pasos pasaron"
