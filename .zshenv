# macOS opens zsh by default: use Bash for everything except zsh scripts
[[ -n $ZSH_SCRIPT ]] && return
export SHELL=/bin/bash
[[ -n $ZSH_EXECUTION_STRING ]] && exec /bin/bash -l -c "$ZSH_EXECUTION_STRING" "$ZSH_ARGZERO" "$@"
[[ -o interactive || -o login ]] && exec /bin/bash -l
