# Tab completions

# The bash-completion package: most commands' options
if [ -f /usr/share/bash-completion/bash_completion ]; then
    source /usr/share/bash-completion/bash_completion
elif [ -f /etc/bash_completion ]; then
    source /etc/bash_completion
fi

# Git's, from Apple's Command Line Tools
if [ -f /Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash ]; then
    source /Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash
fi

# snip: Tab on its first argument offers your snippets (the folders in ~/.config/snip), typed
# in any case; anywhere else, or when no snippet matches, Bash completes files here as usual
_snip() {
    local d
    COMPREPLY=()
    (( COMP_CWORD == 1 )) || return
    shopt -s nocasematch
    for d in ~/.config/snip/*/; do
        d=${d%/} d=${d##*/}
        [[ $d == "$2"* && -d ~/.config/snip/$d ]] && COMPREPLY+=("$d")
    done
    shopt -u nocasematch
}
complete -o default -F _snip snip

# Those for one system. Slow ones go under macOS and Linux, as Git Bash is slow to start.
if [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then
    : # Windows
else
    : # macOS and Linux
fi
