#!/bin/bash
# Emit shell statements reproducing direnv's environment delta for $PWD.
#
# Usage: posix-exports.sh [sh|zsh|fish]   (default: POSIX sh syntax)
#
# Values come from `env` output bytes taken around the delta application in a
# subshell, so quoting, newlines, shell-special names and variables named
# `before`/`after` pass through unchanged. The delta also records the
# post-activation PATH (_T3_DIRENV_LOADED_PATH): user startup files run after
# the system hooks and may rebuild PATH, and direnv's state-aware export would
# not notice. On such drift the activation is rebuilt instead, keeping the
# current PATH as the baseline. direnv's export path is state-aware: nested
# shells reuse an unchanged activation without re-running .envrc, and leaving
# a directory unloads its environment even when the next .envrc is blocked.
mode=${1:-sh}
before=$(/usr/bin/mktemp) || exit 0
after=$(/usr/bin/mktemp) || exit 0
trap '/usr/bin/rm -f "$before" "$after"' EXIT
/usr/bin/env -0 > "$before"
reload=${_T3_DIRENV_RELOAD:-}
if [ -z "$reload" ] && [ -n "${DIRENV_DIR:-}" ] && [ -n "${_T3_DIRENV_LOADED_PATH:-}" ] \
    && [ "${_T3_DIRENV_LOADED_PATH}" != "${PATH}" ]; then
    # PATH drifted after activation (user startup files run after ours).
    reload=1
fi
(
    if [ -n "$reload" ]; then
        # Forced rebuild (login shells after Debian's PATH reset, or PATH
        # drift). Undo the previous activation first: its variables would
        # otherwise become part of the new baseline and could never be unset
        # on leaving the directory. Unloading from `/` (no .envrc lookup goes
        # above it) keeps project directories and TMPDIR out of the search,
        # and the current PATH survives the undo step as the rebuild baseline.
        _t3_path=$PATH
        eval "$(cd / && env _T3_DIRENV_RELOAD=1 /usr/local/bin/direnv export bash)" >/dev/null || true
        PATH=$_t3_path
        eval "$(env -u DIRENV_DIR -u DIRENV_DIFF -u DIRENV_FILE -u DIRENV_WATCHES -u DIRENV_ENV \
            _T3_DIRENV_RELOAD=1 /usr/local/bin/direnv export bash)" >/dev/null || true
    else
        # direnv exits non-zero for blocked/failing .envrc files but still
        # prints the unload delta; keep whatever it emitted. Only an empty
        # delta means "nothing to do".
        eval "$(/usr/local/bin/direnv export bash)" >/dev/null || true
    fi
    exec /usr/bin/env -0
) > "$after"
declare -A b a
while IFS= read -r -d '' kv; do n=${kv%%=*}; b[$n]=${kv#*=}; done < "$before"
while IFS= read -r -d '' kv; do n=${kv%%=*}; a[$n]=${kv#*=}; done < "$after"
emit_set() {
    case "$mode" in
        fish) v=${2//\\/\\\\}; v=${v//\'/\\\'}; printf "set -gx %s '%s'\n" "$1" "$v" ;;
        *)    v=${2//\'/\'\\\'\'}; printf "export %s='%s'\n" "$1" "$v" ;;
    esac
}
emit_unset() {
    case "$mode" in
        fish) printf 'set -e %s\n' "$1" ;;
        *)    printf 'unset %s\n' "$1" ;;
    esac
}
for n in "${!b[@]}"; do
    [[ $n =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue
    [ "$n" = _T3_DIRENV_LOADED_PATH ] && continue
    [[ ${a[$n]+x} ]] || emit_unset "$n"
done
for n in "${!a[@]}"; do
    [[ $n =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue
    [ "$n" = _T3_DIRENV_LOADED_PATH ] && continue
    [[ ${b[$n]+x} && ${b[$n]} == "${a[$n]}" ]] && continue
    emit_set "$n" "${a[$n]}"
done
# Record the activated PATH, or clear the record when nothing is active.
if [ -n "${a[DIRENV_DIR]-}" ]; then
    emit_set _T3_DIRENV_LOADED_PATH "${a[PATH]:-${PATH}}"
elif [ -n "${b[_T3_DIRENV_LOADED_PATH]-}" ]; then
    emit_unset _T3_DIRENV_LOADED_PATH
fi