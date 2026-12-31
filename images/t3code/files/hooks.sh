# direnv integration for every shell in the t3code image.
#
# Sourced from /etc/profile.d/direnv.sh (login shells), /etc/bash.bashrc
# (interactive bash), /etc/zshenv (all zsh), BASH_ENV (one-shot bash
# commands) and the fish equivalent. It loads the .envrc/.env environment of
# $PWD so "devenv is loaded" no matter how the shell starts. Safe to source
# more than once per shell: loading happens once, and the prompt hook is
# (re)installed whenever it is missing — source this file again after a
# ~/.bashrc that replaces PROMPT_COMMAND. Root shells are skipped: .envrc
# files are user-approved code and must not run elevated. Shells started
# through `direnv exec` keep the selected environment: the wrapper suppresses
# exports until $PWD changes (see /usr/local/bin/direnv). All activation goes
# through /etc/direnv/posix-exports.sh, which also rebuilds the environment
# when user startup files changed PATH after activation.
if [ -n "${_T3_DIRENV_HELPER:-}" ]; then
    # Startup of the export helper itself; never recurse into loading.
    return 0 2>/dev/null || exit 0
fi
case "${0##*/}" in
    direnv)
        # Startup of the direnv wrapper itself (BASH_ENV is read before its
        # body can set the evaluation mark). Loading here would update the
        # wrapper's own environment and make the real export emit no delta.
        return 0 2>/dev/null || exit 0 ;;
esac
if [ "$(/usr/bin/id -u)" -ne 0 ] && [ -x /usr/local/bin/direnv ] && [ -z "${_T3_DIRENV_IN_EVAL:-}" ]; then
    case ":${PATH}:" in
        *:/nix/var/nix/profiles/per-user/agent/profile/bin:*) ;;
        *) PATH="${PATH}:/nix/var/nix/profiles/per-user/agent/profile/bin:/home/agent/.nix-profile/bin"; export PATH ;;
    esac
    _t3_direnv_prompt() {
        eval "$(_T3_DIRENV_HELPER=1 /etc/direnv/posix-exports.sh)"
    }
    case "$-" in
        *i*)
            # Interactive shells also reload on every prompt; the initial
            # load covers `bash -ic '<command>'`, which never shows a prompt.
            if [ -n "${BASH_VERSION:-}" ]; then
                case ";${PROMPT_COMMAND:-};" in
                    *"_t3_direnv_prompt"*) ;;
                    *) PROMPT_COMMAND="_t3_direnv_prompt${PROMPT_COMMAND:+;$PROMPT_COMMAND}" ;;
                esac
            elif [ -n "${ZSH_VERSION:-}" ]; then
                case " ${precmd_functions:-} " in
                    *"_t3_direnv_prompt"*) ;;
                    # eval: zsh array syntax must not reach POSIX parsers.
                    *) eval 'precmd_functions=(${precmd_functions:-} _t3_direnv_prompt)' ;;
                esac
            fi ;;
    esac
    if [ -z "${_T3_DIRENV_LOADED:-}" ]; then
        _T3_DIRENV_LOADED=1
        _t3_direnv_prompt || true
    fi
fi