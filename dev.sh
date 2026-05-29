#!/usr/bin/env bash
# Run Go API + Flutter web from one terminal (macOS/Linux).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"

if [[ ! -f "$ROOT/backend/.env" ]]; then
  cp "$ROOT/backend/.env.example" "$ROOT/backend/.env"
  echo "Created backend/.env from .env.example"
fi

cleanup() {
  if [[ -n "${BACKEND_PID:-}" ]] && kill -0 "$BACKEND_PID" 2>/dev/null; then
    echo ""
    echo "Stopping API (PID $BACKEND_PID)..."
    kill "$BACKEND_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

echo "=== Sapience full stack ==="
echo "API:       http://localhost:8081/api"
echo "Dashboard: http://localhost:8080"
echo "Phone cam: http://localhost:8081/stream?room=default"
echo ""

echo "[api] Starting Go backend on :8081..."
( cd "$ROOT/backend" && go run . ) &
BACKEND_PID=$!

for i in $(seq 1 30); do
  if curl -sf "http://localhost:8081/health" >/dev/null 2>&1; then
    echo "[api] Ready"
    break
  fi
  if ! kill -0 "$BACKEND_PID" 2>/dev/null; then
    echo "Backend exited before becoming ready."
    exit 1
  fi
  sleep 1
done

echo "[web] Starting Flutter (Chrome :8080)..."
cd "$ROOT/copilot_app_frontend"
flutter pub get >/dev/null
flutter run -d chrome --web-port=8080 \
  --dart-define=API_URL=http://localhost:8081/api \
  --dart-define=ENV=development \
  --dart-define=ENABLE_LOGGING=true
