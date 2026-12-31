# t3code: load direnv environments for every fish shell.
# Root shells are skipped: .envrc files are user-approved code and must not
# run elevated. Shells spawned while direnv evaluates .envrc must not load
# again (_T3_DIRENV_IN_EVAL). Shells from `direnv exec DIR` keep DIR's
# environment: the wrapper suppresses exports until $PWD changes. All
# activation goes through /etc/direnv/posix-exports.sh, which also rebuilds
# the environment when user startup files changed PATH after activation.
function direnv
    /usr/local/bin/direnv $argv
end
if test (/usr/bin/id -u) -ne 0; and not set -q _T3_DIRENV_IN_EVAL
    if not contains -- /nix/var/nix/profiles/per-user/agent/profile/bin $PATH
        set -gx PATH $PATH /nix/var/nix/profiles/per-user/agent/profile/bin /home/agent/.nix-profile/bin
    end
    function __t3_direnv_prompt --on-event fish_prompt
        /etc/direnv/posix-exports.sh fish | source
    end
    /etc/direnv/posix-exports.sh fish | source
end