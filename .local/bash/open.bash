# open - open files, folders and links in their apps: the same on Windows, macOS and Linux.
#
#   open [<file, folder or link>...]
#   <command> | open
#
# A folder opens in Explorer, Finder or the file manager, and a link (https:, mailto:)
# in its app. On its own, it opens the folder you're in. After a |, it opens what the
# command prints, one per line: "proj photo | open".
#
# Scripts and console programs run in this terminal, from their own folder, so what they
# print stays here. But a type you've set a windowed app for, like an editor, opens in that.
#
# On Windows, a path can be 'C:\Users' (quoted, or Bash drops the \) or /c/Users, and
# shell:Downloads and ms-settings: are links too. On macOS, options work as in its own
# open, which then does it all: "open -a Safari page.html". In WSL, your Windows apps open
# things, but scripts still run in Linux.

unalias open 2> /dev/null # From an older version of these files; it would win over the function

open() {
    local arg path run lines=() piped= status=0
    local link='^[A-Za-z][A-Za-z0-9+.-]+:' # A scheme and ":"; a drive letter is only one letter
    local unquoted='^[A-Za-z]:[^/\\]'      # C:Users: what Bash leaves of an unquoted C:\Users
    if (( $# == 1 )) && [[ $1 == -h || $1 == --help ]]; then
        while IFS= read -r arg && [ -n "$arg" ]; do # This file's header
            arg=${arg#\#}
            echo "${arg# }"
        done < "${BASH_SOURCE[0]}"
        return
    elif (( $# == 0 )) && [ -t 0 ]; then
        set -- .
    elif (( $# == 0 )); then
        while IFS= read -r arg || [ -n "$arg" ]; do
            arg=${arg%$'\r'} # Windows programs end lines with one
            [ -z "$arg" ] || lines+=("$arg")
        done
        (( ${#lines[@]} > 0 )) || return 1 # The command found nothing, or failed and said why
        piped=1
        set -- "${lines[@]}"
    elif [[ $OSTYPE == darwin* ]]; then
        for arg; do
            [[ $arg == -* ]] || continue
            command open "$@"
            return
        done
    fi
    for arg; do
        path=$(_open_path "$arg")
        if [ -e "$path" ]; then
            run=()
            [ ! -f "$path" ] || _open_runner "$path"
            if (( ${#run[@]} == 0 )); then
                _open_app "$path"
            elif [ -n "$piped" ]; then # What you type goes to the script, not the list of files
                (cd -- "${path%/*}/" && "${run[@]}" < /dev/tty)
            else
                (cd -- "${path%/*}/" && "${run[@]}")
            fi || status=$?
        elif [[ $arg =~ $link ]]; then
            _open_app "$arg" || status=$?
        elif [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]] && [[ $arg =~ $unquoted ]]; then
            echo "open: $arg: No such file or directory (Bash drops the \\ from an unquoted path; quote it: open '${arg:0:2}\\...')" >&2
            status=1
        else
            echo "open: $arg: No such file or directory" >&2
            status=1
        fi
    done
    return $status
}

# _open_runner <path>: sets run to the command for a script or console program, from its folder
_open_runner() {
    local name=./${1##*/} type magic line program option main windows=
    [[ $OSTYPE != msys* && $OSTYPE != cygwin* ]] || windows=1
    ! _open_windowed "$1" || return 0
    type=$(printf %s "$name" | tr A-Z a-z)
    magic=$(od -An -tx1 -N 4 -- "$1" | tr -d ' \n')
    if [[ $magic == 2321* && ! ($windows && $type == *.py) ]]; then # "#!": its first line says what runs it
        run=("$name")
        if [ ! -x "$1" ]; then # So do as that line says; Git on Windows doesn't mark scripts executable
            IFS= read -r line < "$1"
            read -r program option <<< "${line#??}"
            run=("$program" ${option:+"$option"} "$name")
        fi
        return
    fi
    case $type in
        *.py) if [ -n "$windows" ]; then run=(py "$name"); else run=(python3 "$name"); fi ;; # py reads a #! line itself
        *.sh | *.bash) run=(bash "$name") ;;
        *.js | *.[cm]js | *.[cm]ts) run=(node "$name") ;;
        *.ts) [[ $magic == 4740* ]] || run=(node "$name") ;; # How a video starts, which .ts can be too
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
                while IFS= read -r line; do grep -l '^func main()' "$line"; done)
            [[ $main != "${name#./}" ]] || run=(go run .) ;;
        *.ps1)
            if [ -n "$windows" ]; then # On its own, PowerShell starts elsewhere if the folder has [ ] in its name
                run=(powershell -Command "Set-Location -LiteralPath ([Environment]::CurrentDirectory)
                    & '${name//\'/\'\'}'; exit \$LASTEXITCODE")
            else
                run=(pwsh "$name")
            fi ;;
        *.bat | *.cmd) [ -z "$windows" ] || run=("$name") ;;
        *.exe) [ -z "$windows" ] || ! _open_console "$1" || run=("$name") ;;
        *) # A program on Linux or macOS
            case $magic in
                7f454c46 | cffaedfe | cafebabe) [ ! -x "$1" ] || run=("$name") ;;
            esac ;;
    esac
}

# Each system's own part:
#   _open_path <path>: the whole path, the way Bash writes it
#   _open_app <path or link>: opens it in its app
#   _open_windowed <path>: whether you've set an app for its type yourself, and a windowed one
if [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then

    _open_path() { cygpath -ua -- "$1" 2> /dev/null; }
    _open_app() {
        local win=$1
        [ ! -e "$1" ] || win=$(cygpath -wa -- "$1")
        if [[ $win == *[,=]* ]]; then
            # Explorer splits what it's given at these, so PowerShell opens it
            MSYS2_ENV_CONV_EXCL=OPEN_PATH OPEN_PATH=$win powershell.exe -NoProfile -NonInteractive \
                -Command '[void][Diagnostics.Process]::Start($env:OPEN_PATH)'
        else
            explorer "$win"
            return 0 # Its own status is 1 even when it worked
        fi
    }
    _open_windowed() { # Open with > Always
        local registry=/proc/registry class app
        [[ ${1##*/} == *.* ]] || return
        class=$registry/HKEY_CURRENT_USER/Software/Microsoft/Windows/CurrentVersion/Explorer/FileExts/.${1##*.}/UserChoice/ProgId
        [ -f "$class" ] || return
        IFS= read -r class < "$class"
        class=$registry/HKEY_CLASSES_ROOT/${class//\\//}/shell
        [ -d "$class" ] || return # An app since uninstalled
        if [ ! -f "$class/open/command/@" ]; then # A Store app
            IFS= read -r app < "$class/open/PackageId"
            [[ $app != Microsoft.Zune* ]] # Media Player: Windows gives it .ts itself, as a video type
            return
        fi
        IFS= read -r app < "$class/open/command/@"
        case $app in
            \"*) app=${app#\"} app=${app%%\"*} ;;
            *) app=${app%%.[Ee][Xx][Ee]*}.exe ;;
        esac
        [ "$app" != %1 ] || return # The file itself, as for .bat
        [ ! -f "$app" ] || ! _open_console "$app"
    }
    _open_console() { # Whether an .exe is a console program: its header, whose place is at byte 60, says 3
        local header
        header=$(od -An -tu4 -j 60 -N 4 -- "$1")
        (( $(od -An -tu2 -j $((header + 92)) -N 2 -- "$1") == 3 ))
    }

elif [[ $OSTYPE == darwin* ]]; then

    _open_path() { case $1 in .) echo "$PWD" ;; /*) echo "$1" ;; *) echo "$PWD/$1" ;; esac; }
    _open_app() { command open "$1"; }
    _open_windowed() { # Get Info > Open with > Change All
        local app
        app=$(defaults read ~/Library/Preferences/com.apple.LaunchServices/com.apple.launchservices.secure LSHandlers 2> /dev/null |
            awk -v name="${1##*/}" -v type="$(mdls -raw -name kMDItemContentType "$1")" '
                BEGIN { ending = name ~ /\./ ? tolower(name) : ""; sub(/.*\./, "", ending) }
                { gsub(/[";]/, "") }
                $1 == "LSHandlerContentTag" || $1 == "LSHandlerContentType" { fits = $3 == type || $3 == ending }
                $1 == "LSHandlerRoleAll" && $3 != "-" { if (fits) print $3; fits = 0 }')
        case $app in '' | com.apple.[Tt]erminal | com.googlecode.iterm2) return 1 ;; esac
    }

elif [ -n "$WSL_DISTRO_NAME" ]; then

    _open_path() { case $1 in .) echo "$PWD" ;; /*) echo "$1" ;; *) echo "$PWD/$1" ;; esac; }
    _open_app() { # As on Windows
        local win=$1
        [ ! -e "$1" ] || win=$(wslpath -wa "$1") || return
        if [[ $win == *[,=]* ]]; then
            OPEN_PATH=$win WSLENV=OPEN_PATH powershell.exe -NoProfile -NonInteractive \
                -Command '[void][Diagnostics.Process]::Start($env:OPEN_PATH)'
        else
            explorer.exe "$win"
            return 0
        fi
    }
    _open_windowed() { return 1; } # Windows' choices are for its own programs

else

    _open_path() { case $1 in .) echo "$PWD" ;; /*) echo "$1" ;; *) echo "$PWD/$1" ;; esac; }
    _open_app() { xdg-open "$1"; }
    _open_windowed() { # Open with > Set as default
        local type app dir dirs
        [ -n "$DISPLAY$WAYLAND_DISPLAY" ] || return
        type=$(xdg-mime query filetype "$1") || return
        app=$(awk -F '[=;]' -v type="$type" '
            /^\[/ { on = $0 == "[Default Applications]" }
            on && $1 == type { print $2; exit }' "${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list" 2> /dev/null)
        [ -n "$app" ] || return
        IFS=: read -r -a dirs <<< "${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
        for dir in "${dirs[@]}"; do
            [ -f "$dir/applications/$app" ] || continue
            ! grep -qx 'Terminal=true' "$dir/applications/$app"
            return
        done
        return 1 # An app since uninstalled
    }

fi
