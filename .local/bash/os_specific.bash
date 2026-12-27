# Set the Bash settings for this OS
if [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then

    # Windows Aliases
    alias ls='ls --color=auto --show-control-chars'
    # Windows has its own python and py; its python3 can be a stub that opens the Store
    unalias python py
    # Windows' own ssh rather than Git's: under Windows Terminal, Git's passes a Windows
    # SSH server's keys through as raw codes (;29;0;1;8;1_...) at the start of a session.
    # Git's own commands still use Git's ssh; this is only the ssh you type.
    alias ssh="${SYSTEMROOT//\\//}/System32/OpenSSH/ssh.exe"

    # open: opens each file or folder with its Windows app (a folder in Explorer), or a link
    # (https:, mailto:, shell:Downloads, ms-settings:...). Paths can be written either way,
    # 'C:\Users' (quoted, or Bash drops the \) or /c/Users. Explorer says nothing for a path
    # that doesn't exist, so that is an error here. Scripts and console programs run in this
    # terminal, from their own folder: Windows would give them a window that closes as they end.
    # But a type you've set a windowed app for in Windows, like an editor, opens in that.
    # An open alias from an older version of this file would win over the function, so it goes.
    # "function open", not "open()": that would be read as the alias, and define explorer().
    unalias open 2> /dev/null
    function open {
        local arg path win run status=0
        local link='^[A-Za-z][A-Za-z0-9+.-]+:' # A scheme and ":"; a drive letter is only one letter
        local unquoted='^[A-Za-z]:[^/\\]'      # C:Users: what Bash leaves of an unquoted C:\Users
        if (( $# == 0 )); then
            echo "usage: open <file, folder or link>..." >&2
            return 2
        fi
        for arg; do
            if [[ $arg =~ $link ]]; then
                explorer "$arg"
            elif path=$(cygpath -ua -- "$arg" 2> /dev/null) && [ -e "$path" ]; then
                win=$(cygpath -wa -- "$path")
                run=()
                [ ! -f "$path" ] || _open_runner "$path"
                if (( ${#run[@]} > 0 )); then
                    (cd -- "${path%/*}/" && "${run[@]}") || status=$?
                elif [[ $win == *,* ]]; then
                    # Explorer splits what it's given at commas, so PowerShell opens these
                    OPEN_PATH=$win powershell.exe -NoProfile -NonInteractive \
                        -Command 'Invoke-Item -LiteralPath $env:OPEN_PATH'
                else
                    explorer "$win"
                fi
            elif [[ $arg =~ $unquoted ]]; then
                echo "open: $arg: No such file or directory (Bash drops the \\ from an unquoted path; quote it: open '${arg:0:2}\\...')" >&2
                status=1
            else
                echo "open: $arg: No such file or directory" >&2
                status=1
            fi
        done
        return $status # Explorer's own status is 1 even when it worked, so it isn't used
    }
    _open_runner() { # Sets run to the command for a script or console program, from its folder
        local name=./${1##*/} start= main
        ! _open_windowed "$name" || return 0
        IFS= read -r -n 2 start < "$1"
        if [[ $start == '#!' && ${1,,} != *.py ]]; then # Its first line says what runs it
            run=("$name")
            return
        fi
        case ${1,,} in
            *.py) run=(py "$name") ;; # Reads a #! line itself
            *.sh | *.bash) run=(bash "$name") ;;
            *.js | *.[cm]js | *.ts | *.[cm]ts) run=(node "$name") ;;
            *.rb) run=(ruby "$name") ;;
            *.pl) run=(perl "$name") ;;
            *.php) run=(php "$name") ;;
            *.lua) run=(lua "$name") ;;
            *.r) run=(Rscript "$name") ;;
            *.jl) run=(julia "$name") ;;
            *.dart) run=(dart run "$name") ;;
            *.java) run=(java "$name") ;; # With the classes it uses from files beside it
            *.go) # Go leaves out the files beside it, so if its folder's program starts in it, all of that
                run=(go run "$name")
                main=$(cd -- "${1%/*}/" && go list -f '{{join .GoFiles "\n"}}' 2> /dev/null |
                    xargs -rd '\n' grep -l '^func main()')
                [[ $main != "${name#./}" ]] || run=(go run .) ;;
            *.ps1) # On its own, PowerShell starts elsewhere if the folder has [ ] in its name
                run=(powershell -Command "Set-Location -LiteralPath ([Environment]::CurrentDirectory)
                    & '${name//\'/\'\'}'; exit \$LASTEXITCODE") ;;
            *.bat | *.cmd) run=("$name") ;;
            *.exe) ! _open_console "$1" || run=("$name") ;;
        esac
    }
    _open_console() { # Whether an .exe is a console program: its header, whose place is at byte 60, says 3
        local header
        header=$(od -An -tu4 -j 60 -N 4 -- "$1")
        (( $(od -An -tu2 -j $((header + 92)) -N 2 -- "$1") == 3 ))
    }
    _open_windowed() { # Whether you've set an app for this type (Open with > Always), and it's a windowed one
        local registry=/proc/registry class app
        [[ ${1##*/} == *.* ]] || return
        class=$registry/HKEY_CURRENT_USER/Software/Microsoft/Windows/CurrentVersion/Explorer/FileExts/.${1##*.}/UserChoice/ProgId
        [ -f "$class" ] || return
        IFS= read -r class < "$class"
        class=$registry/HKEY_CLASSES_ROOT/${class//\\//}/shell
        [ -d "$class" ] || return           # An app since uninstalled
        [ -f "$class/open/command/@" ] || return 0 # A Store app
        IFS= read -r app < "$class/open/command/@"
        case $app in
            \"*) app=${app#\"} app=${app%%\"*} ;;
            *) app=${app%%.[Ee][Xx][Ee]*}.exe ;;
        esac
        [ "$app" != %1 ] || return # The file itself, as for .bat
        [ ! -f "$app" ] || ! _open_console "$app"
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
    # Apple's Bash: don't print "The default interactive shell is now zsh" at each start
    export BASH_SILENCE_DEPRECATION_WARNING=1
    # Git's Tab completion, from Apple's Command Line Tools
    if [ -f /Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash ]; then
        source /Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash
    fi
    # macOS's terminal driver takes Ctrl+O (discard output) before any program sees it
    [ ! -t 0 ] || stty discard undef

elif [[ $OSTYPE == linux* ]]; then

    # Linux Aliases
    alias ls='ls --color=auto --show-control-chars'
    if command -v xdg-open > /dev/null; then
        alias open='xdg-open' # Like macOS's open: a file or folder in its app, or a web address
    fi

fi
