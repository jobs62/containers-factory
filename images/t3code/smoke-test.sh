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
  /nix/var/nix/profiles/per-user/agent/profile/bin/nix --version
  direnv --version
  zsh --version
  fish --version
'
# Nix + direnv: declarative per-directory environments, unprivileged. These
# assertions target the image identity; SMOKE_TEST_USER overrides it only for
# rootless Podman diagnostics of the version checks above.
if [ -z "${SMOKE_TEST_USER:-}" ]; then
"$RUNTIME" run --rm -i "${run_args[@]}" --entrypoint /bin/bash "$IMAGE" -s <<'EOF'
set -euo pipefail
test "$(nix eval --expr '1 + 1')" = 2
nix config show experimental-features | grep -q flakes
test "$(nix config show sandbox)" = false
# a derivation builds as the image user, with no daemon and no privileges
nix build --no-link --offline --impure --expr 'derivation {
  name = "t3code-smoke";
  system = builtins.currentSystem;
  builder = "/bin/sh";
  args = [ "-c" "echo ok > \"$out\"" ];
}' >/dev/null
# Debian's /etc/profile resets PATH: login shells must still resolve nix
nix_path=$(bash -lc 'command -v nix')
test "$nix_path" = /nix/var/nix/profiles/per-user/agent/profile/bin/nix

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/tool" "$tmp/blocked"
printf '#!/bin/sh\necho ok\n' > "$tmp/tool/smoke-tool"
chmod +x "$tmp/tool/smoke-tool"
cat > "$tmp/.envrc" <<'ENVRC'
export SMOKE_ENV=loaded
export TABBED="$(printf 'a\tb')"
export PATH="$PWD/tool:$PATH"
export NIX_EVAL="$(nix eval --expr '1 + 1')"
zsh -c true   # .envrc may spawn shells; the hooks must not re-enter
echo x >> /tmp/t3code-envrc-evals
unset GONE
ENVRC
printf '%s\n' 'export NOPE=1' > "$tmp/blocked/.envrc"
: > /tmp/t3code-envrc-evals
direnv allow "$tmp/.envrc"
tabbed=$(printf 'a\tb')
# every shell family loads the environment of $PWD through the shell hooks
out=$(timeout 60 bash -c 'cd "$1" && bash -c "printf %s \"\$SMOKE_ENV\""' _ "$tmp")
test "$out" = loaded
out=$(cd "$tmp" && zsh -c 'printf %s "$SMOKE_ENV"'); test "$out" = loaded
out=$(cd "$tmp" && fish -c 'printf %s "$SMOKE_ENV"'); test "$out" = loaded
out=$(cd "$tmp" && bash -ic 'printf %s "$SMOKE_ENV"' 2>/dev/null); test "$out" = loaded
out=$(cd "$tmp" && fish -ic 'printf %s "$SMOKE_ENV"' 2>/dev/null); test "$out" = loaded
out=$(cd "$tmp" && sh -c '. /etc/profile.d/direnv.sh; printf %s "$SMOKE_ENV"'); test "$out" = loaded
# POSIX sh gets tab values and removals too
out=$(cd "$tmp" && sh -c '. /etc/profile.d/direnv.sh; printf %s "$TABBED"'); test "$out" = "$tabbed"
out=$(cd "$tmp" && GONE=1 sh -c '. /etc/profile.d/direnv.sh; printf %s "${GONE+x}"'); test -z "$out"
# nested shells reuse the activation instead of re-running .envrc
: > /tmp/t3code-envrc-evals
out=$(cd "$tmp" && bash -c 'bash -c "printf %s \"\$SMOKE_ENV\""')
test "$out" = loaded
test "$(wc -l < /tmp/t3code-envrc-evals)" = 1
# a login shell from an already-loaded session keeps the loaded toolchain,
# and .envrc evaluation still finds nix on PATH there
out=$(cd "$tmp" && direnv exec . bash -lc 'command -v smoke-tool')
test "$out" = "$tmp/tool/smoke-tool"
out=$(cd "$tmp" && direnv exec . bash -lc 'printf %s "$NIX_EVAL"')
test "$out" = 2
# prompt hooks reload after cd, not only at startup. direnv approvals are
# content-keyed: edits are re-approved before reloading.
mkdir "$tmp/second"
printf '%s\n' 'export SMOKE_ENV=second' > "$tmp/second/.envrc"
direnv allow "$tmp/second/.envrc"
out=$(cd "$tmp/second" && bash -c 'printf %s "$SMOKE_ENV"' 2>/dev/null)
test "$out" = second
out=$(cd "$tmp/second" && bash -c 'printf "\nexport SMOKE_ENV=reloaded\n" > .envrc; direnv allow .envrc; direnv reload >/dev/null 2>&1; eval "$(direnv export bash)"; printf %s "$SMOKE_ENV"' 2>/dev/null)
test "$out" = reloaded
# direnv exec with DIR != $PWD keeps that directory's environment, even
# through a login shell whose /etc/profile resets PATH
out=$(cd "$tmp" && direnv exec "$tmp/second" bash -c 'printf %s "$SMOKE_ENV"')
test "$out" = second
out=$(cd "$tmp" && direnv exec "$tmp/second" bash -lc 'printf %s "$SMOKE_ENV"')
test "$out" = second
out=$(cd "$tmp" && bash -ic 'cd "$1" && eval "${PROMPT_COMMAND:-}"; printf %s "${SMOKE_ENV:-}"' _ "$tmp/second" 2>/dev/null)
test "$out" = second
# a user rc that replaces PROMPT_COMMAND gets the hook back by re-sourcing
printf '%s\n' 'PROMPT_COMMAND="my_prompt"' '. /etc/direnv/hooks.sh' > "$tmp/user-rc"
out=$(cd "$tmp" && bash --rcfile "$tmp/user-rc" -ic 'cd "$1" && eval "${PROMPT_COMMAND:-}" >/dev/null 2>&1; printf %s "${SMOKE_ENV:-}"' _ "$tmp/second" 2>/dev/null)
test "$out" = second
# exported shell functions survive direnv exec
t3smokefn() { echo fnok; }
export -f t3smokefn
out=$(cd "$tmp" && direnv exec . bash -c 't3smokefn' 2>/dev/null)
test "$out" = fnok
# a login shell that moved on activates its own directory, not the locked one
out=$(cd "$tmp/second" && direnv exec "$tmp/second" bash -c 'cd "$1" && bash -lc "printf %s \"\$SMOKE_ENV\""' _ "$tmp" 2>/dev/null)
test "$out" = loaded
# user startup files that rebuild PATH are reconciled on the next hook run
out=$(cd "$tmp" && bash --rcfile <(printf 'PATH=/usr/bin:/bin\n. /etc/direnv/hooks.sh\n') -ic 'eval "${PROMPT_COMMAND:-}" >/dev/null 2>&1; command -v smoke-tool' 2>/dev/null | tail -1)
test "$out" = "$tmp/tool/smoke-tool"
out=$(cd "$tmp" && zsh -c 'PATH=/usr/bin:/bin; source /etc/zshenv >/dev/null 2>&1; _t3_direnv_prompt >/dev/null 2>&1; command -v smoke-tool' 2>/dev/null | tail -1)
test "$out" = "$tmp/tool/smoke-tool"
# a .envrc-set BASH_ENV belongs to the command, not to direnv's own launches
mkdir -p "$tmp/benv"
printf '%s\n' 'export BASH_ENV=/nonexistent-startup-file' > "$tmp/benv/.envrc"
direnv allow "$tmp/benv/.envrc"
out=$(cd "$tmp/benv" && direnv exec . /usr/bin/printenv BASH_ENV 2>/dev/null)
test "$out" = /nonexistent-startup-file
out=$(cd "$tmp/benv" && direnv exec . bash -c 'printf %s "${BASH_ENV:-unset}"' 2>/dev/null)
test "$out" = /nonexistent-startup-file
# leaving for a blocked .envrc unloads the previous environment
out=$(cd "$tmp" && bash -c 'cd "$1" && bash -c "printf %s \"\${SMOKE_ENV:-}\""' _ "$tmp/blocked")
test -z "$out"
# hooks wired for every shell family in the image
test -f /etc/profile.d/direnv.sh
test -f /etc/zshenv
test -f /etc/zsh/zshenv
test -f /etc/fish/conf.d/direnv.fish
EOF
# Root shells never evaluate user-approved .envrc code at all.
"$RUNTIME" run --rm -i --user 0 --entrypoint /bin/bash "$IMAGE" -s <<'EOF'
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf '%s\n' 'touch /tmp/t3code-root-evaluated' 'export SMOKE_ENV=loaded' > "$tmp/.envrc"
direnv allow "$tmp/.envrc"
out=$(cd "$tmp" && bash -c 'printf %s "${SMOKE_ENV:-}"'); test -z "$out"
out=$(cd "$tmp" && zsh -c 'printf %s "${SMOKE_ENV:-}"'); test -z "$out"
out=$(cd "$tmp" && fish -c 'printf %s "${SMOKE_ENV:-}"'); test -z "$out"
# login shells with inherited direnv state are equally inert
out=$(cd "$tmp" && DIRENV_DIR="-$tmp" DIRENV_DIFF=x bash -lc 'printf %s "${SMOKE_ENV:-}"'); test -z "$out"
test ! -e /tmp/t3code-root-evaluated
EOF
fi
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
