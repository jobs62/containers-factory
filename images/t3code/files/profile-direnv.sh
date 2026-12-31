# t3code: Nix tools and direnv environments for login shells.
# Debian's /etc/profile resets PATH before sourcing this file. If a direnv
# environment was active, that also drops the tool paths from its .envrc, and
# direnv's state-aware export would not notice; rebuild the delta explicitly.
# Root shells and .envrc evaluations never do either.
case "${PATH}" in
    /usr/local/bin:/usr/bin:/bin:/usr/local/games:/usr/games|/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin)
        if [ "$(/usr/bin/id -u)" -ne 0 ] && [ -z "${_T3_DIRENV_IN_EVAL:-}" ]; then
            _t3_here=$(/usr/bin/pwd -P 2>/dev/null) || _t3_here=${PWD:-.}
            # Same tool precedence as hooks.sh: Nix profile paths come last.
            _t3_nix_path="${PATH}:/nix/var/nix/profiles/per-user/agent/profile/bin:/home/agent/.nix-profile/bin"
            _t3_target=""
            if [ -n "${_T3_DIRENV_LOCK:-}" ] && [ "${_T3_DIRENV_LOCK_PWD:-}" = "${_t3_here}" ]; then
                # `direnv exec DIR` shell still at its starting directory:
                # restore DIR's environment, never $PWD's.
                _t3_target=${_T3_DIRENV_LOCK}
            fi
            if [ -n "${_t3_target}" ] || [ -n "${DIRENV_DIR:-}" ]; then
                eval "$(cd "${_t3_target:-.}" 2>/dev/null \
                    && PATH="${_t3_nix_path}" \
                    _T3_DIRENV_HELPER=1 _T3_DIRENV_RELOAD=1 /etc/direnv/posix-exports.sh)" || true
            fi
        fi
        ;;
esac
if [ -f /etc/direnv/hooks.sh ]; then
    . /etc/direnv/hooks.sh
fi