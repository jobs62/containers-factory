#!/usr/bin/env bash
# Build locally, or test the exact CI-built image (IMAGE=... SKIP_BUILD=1).
set -euo pipefail
cd "$(dirname "$0")"
IMAGE="${IMAGE:-t3code:smoke}"
RUNTIME="${RUNTIME:-docker}"
NAME="t3code-smoke-${RANDOM}-$$"
PORT="${PORT:-13773}"
if [ -z "${SKIP_BUILD:-}" ]; then
  "$RUNTIME" build -t "$IMAGE" .
fi
cleanup() { "$RUNTIME" rm -f "$NAME" >/dev/null 2>&1 || true; }
trap cleanup EXIT

run_args=()
if [ -n "${SMOKE_TEST_USER:-}" ]; then run_args+=(--user "$SMOKE_TEST_USER"); fi
# All commands use the image identity unless single-ID rootless Podman is
# explicitly requested for local diagnostics. CI never sets this override.
if [ -z "${SMOKE_TEST_USER:-}" ]; then
  test "$("$RUNTIME" run --rm --entrypoint id "$IMAGE" -u)" = 1000
fi
# shellcheck disable=SC2016
"$RUNTIME" run --rm "${run_args[@]}" --entrypoint /bin/sh "$IMAGE" -c '
  set -eu
  t3 --version
  omp --version
  ocr --version
  ocr-acp --help >/dev/null
  codex --version
  gh --version
  git --version
'
"$RUNTIME" run -d --name "$NAME" "${run_args[@]}" \
  -p "127.0.0.1:${PORT}:3773" "$IMAGE" >/dev/null
ready=false
for _ in $(seq 1 60); do
  if curl -fsS "http://127.0.0.1:${PORT}/" >/dev/null; then ready=true; break; fi
  sleep 1
done
if [ "$ready" != true ]; then
  "$RUNTIME" logs "$NAME" >&2
  exit 1
fi
printf '%s\n' 'T3 HTTP server is ready'
