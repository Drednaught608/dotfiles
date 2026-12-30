# Set the Bash settings for this OS
if [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then

    # Windows Aliases
    alias ls='ls --color=auto --show-control-chars'
    # Windows has its own python, py and pip; its python3 can be a stub that opens the Store
    unalias python py pip
    # Windows' own ssh rather than Git's: under Windows Terminal, Git's passes a Windows
    # SSH server's keys through as raw codes (;29;0;1;8;1_...) at the start of a session.
    # Git's own commands still use Git's ssh; this is only the ssh you type.
    alias ssh="${SYSTEMROOT//\\//}/System32/OpenSSH/ssh.exe"
    # wsl starts in your Linux home, or in the Windows folder given first: wsl . or wsl ../folder.
    # Without a slash it's a command, as usual. Git Bash would change Linux paths to Windows
    # ones, so they go as typed, and only those on a Windows drive change: /c/ is /mnt/c/ there.
    wsl() {
        local start=() args=() arg drive='^/[a-z](/|$)'
        if (( $# == 0 )) || [ "$1" = "$HOME" ]; then # What Bash makes of ~
            start=('~')
        elif [[ $1 == . || $1 == .. || $1 == [!/]*/* || $1 =~ $drive ]] && [ -d "$1" ]; then
            start=(--cd "$(cygpath -ma -- "$1")")
        fi
        [ -z "${start[0]}" ] || shift
        for arg; do
            [[ ! $arg =~ $drive || ! -d ${arg:0:2}/ ]] || arg=/mnt$arg
            args+=("$arg")
        done
        MSYS_NO_PATHCONV=1 command wsl "${start[@]}" "${args[@]}"
    }

    # snip: Tab on its first argument offers your snippets (the folders in ~/.config/snip);
    # anywhere else, or when no snippet matches, Bash completes files here as usual
    _snip() {
        local d
        COMPREPLY=()
        (( COMP_CWORD == 1 )) || return
        for d in ~/.config/snip/*/; do
            [ -d "$d" ] && d=${d%/} && COMPREPLY+=("${d##*/}")
        done
        COMPREPLY=($(compgen -W "${COMPREPLY[*]}" -- "${COMP_WORDS[1]}"))
    }
    complete -o default -F _snip snip

    # Logged in over SSH, Windows' SSH server garbles some pasted text (like text with
    # escape codes in it) inside bracketed paste's start and end markers, and Bash then
    # waits for an end that never comes, frozen. So take a paste as plain typing here.
    if [ -n "$SSH_CONNECTION" ]; then
        bind 'set enable-bracketed-paste off'
        # Windows' SSH server clears the screen as you log in, but whether that also clears
        # the scrollback depends on the Windows version; clear both, the same everywhere
        clear
        # Its console sets the terminal's title to its own path (C:\WINDOWS\system32\conhost.exe),
        # replacing the host name your SSH app shows; set it back at each prompt
        PS1='\[\e]0;\h\a\]'$PS1
    fi

    # Windows' own Vim (gVim or console) starts its terminal's Bash in a folder written the
    # Windows way (C:/Users/...); use the usual /c/Users/... instead, so the prompt shows ~
    # and $PWD matches $HOME
    if [[ $PWD == [A-Za-z]:/* ]]; then
        cd "$(cygpath -u "$PWD")"
    fi
    # It also passes on its own Vim paths (C:\...), which Git Bash's Vim would use and can't
    # read; dropping them lets each Vim find its own. A Vim in Git Bash's Vim gets /usr/...
    if [[ $VIMRUNTIME == [A-Za-z]:\\* ]]; then
        unset VIM VIMRUNTIME MYVIMRC MYVIMDIR
    fi

    # Scoop's Vim over Git Bash's: the same Windows build as gVim, so both name swap files
    # alike and see each other's. Called by its path: Scoop's shim for it fails over SSH,
    # and its folder can't go on PATH (its diff, tee and install would hide Git Bash's).
    # Through the version folder that Scoop's current link points to: over SSH, files
    # reached through that link look like empty folders
    scoop_vim=$(readlink -f ~/scoop/apps/vim/current)/vim.exe
    if [ -f "$scoop_vim" ]; then
        alias vim="$scoop_vim" vi="$scoop_vim" view="$scoop_vim -R" vimdiff="$scoop_vim -d"
        export GIT_EDITOR=$scoop_vim # Git runs core.editor (vim) by PATH, past the aliases
    fi
    # Scoop's ctags too, as gVim's gutentags uses: its folder has only ctags and readtags
    scoop_ctags=$(readlink -f ~/scoop/apps/universal-ctags/current)
    if [ -f "$scoop_ctags/ctags.exe" ]; then
        PATH=$scoop_ctags:$PATH
    fi
    unset scoop_vim scoop_ctags

elif [[ $OSTYPE == darwin* ]]; then

    # MacOS Aliases
    # With CLICOLOR, Apple's ls and diff take --color=auto as GNU's do, so either one works
    export CLICOLOR=1
    alias ls='ls --color=auto'
    alias diff='diff -u --color=auto'
    alias vi='vim' # MacVim has no vi; vi- follows this too
    # Apple's Bash: don't print "The default interactive shell is now zsh" at each start
    export BASH_SILENCE_DEPRECATION_WARNING=1
    # Nor "Saving session..." at each exit, or the folder it makes
    trap - EXIT; rmdir ~/.bash_sessions 2>/dev/null
    # MacVim's gvim, and its vim over Apple's older one; over SSH, its gvim opens in the terminal
    if [ -d /Applications/MacVim.app/Contents/bin ]; then
        PATH=/Applications/MacVim.app/Contents/bin:$PATH
    fi
    # Git's Tab completion, from Apple's Command Line Tools
    if [ -f /Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash ]; then
        source /Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash
    fi
    # macOS's terminal driver takes Ctrl+O (discard output) before any program sees it
    [ ! -t 0 ] || stty discard undef

elif [[ $OSTYPE == linux* ]]; then

    # Linux Aliases
    alias ls='ls --color=auto --show-control-chars'
    # Windows folders let anyone write to them, which ls would warn about with a green background
    [ -z "$WSL_DISTRO_NAME" ] || export LS_COLORS='ow=01;34'

fi
