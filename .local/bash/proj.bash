# proj - go to one of your projects in ~/projects or ~/Projects
#
#   proj <word>...                go to the project
#   proj -o <word>...             open its folder, or a file in it (or --open)
#   proj -o . <word>...           open a file from where you are, or its repo
#   proj <word>... -- <command>   run a command in its folder
#   proj <word>... | <command>    give a command its path
#
# The words can be any part of its name or the folders it's in, in any order, or
# initials: "proj web photo" and "proj pg" find Web/Photo-Gallery. Capitals and
# punctuation don't matter. If several fit equally well, it asks which one.
#
# If some of the words fit a file, -o opens it, which may run a script, and --
# adds it to the end of the command: "proj photo index -- vim".
#
# In WSL it looks in your Windows projects too, and a Linux copy comes first.

proj() {
    local root found=() line keys guess words=() proj_files= print= here= base name= run= command=()
    for line; do
        [ -z "$run" ] || { command+=("$line"); continue; }
        case $line in
            --) run=1 proj_files=all ;;
            -o | --open) proj_files=all ;;
            *) words+=("$line") ;;
        esac
    done
    [ -n "$proj_files" ] || [ -t 1 ] || print=1 proj_files=all
    if [ -n "$run" ] && [ -z "${command[0]-}" ]; then
        echo "proj: -- needs a command after it" >&2
        return 1
    elif [ -n "$print$run" ] && [ -z "${words[0]-}" ]; then
        proj --help >&2 # Not for the other command
        return 1
    fi
    case ${words[0]-} in
        '' | -h | --help)
            while IFS= read -r line && [ -n "$line" ]; do # This file's header
                line=${line#\#}
                echo "${line# }"
            done < "${BASH_SOURCE[0]}"
            return ;;
        .)
            if [ -z "$proj_files" ]; then
                echo "proj: . is for opening a file from here, with -o" >&2
                return 1
            elif (( ${#words[@]} == 1 )) && [ -n "$print" ]; then
                echo "$PWD"
                return
            elif (( ${#words[@]} == 1 )) && [ -n "$run" ]; then
                _proj_name "${PWD##*/}"
                _proj_run . "${command[@]}"
                return
            elif (( ${#words[@]} == 1 )); then
                _proj_name "${PWD##*/}"
                open .
                return
            fi
            here=1 words=("${words[@]:1}") ;;
    esac
    {
        IFS= read -r root
        IFS= read -r guess
        while IFS= read -r line; do
            line=${line/$'\t'//} # A project's file follows it after a tab
            found+=("$line")
        done
    } < <(if [ -n "$here" ]; then _proj_here "${words[@]}"; else _proj_find "${words[@]}"; fi)
    base=$HOME/$root
    if [ -n "$here" ]; then # Its first two lines are "here" or "many", and the way up
        if [ "$root" = many ]; then
            echo "proj: too many files here; go to a smaller folder" >&2
            return 1
        fi
        base=$(cd -- "./$guess" && echo "$PWD") guess=
        name=${base##*/}/ # Shown before each file, as a project's is
        [ ! "$base" -ef "$HOME" ] || name='~/'
    elif [ -z "$root" ]; then
        echo "proj: there's no ~/projects or ~/Projects folder" >&2
        return 1
    fi
    if (( ${#found[@]} == 0 )); then
        if [ -n "$here" ]; then echo "proj: nothing here matches '${words[*]}'" >&2
        else echo "proj: no project${proj_files:+ or file} matches '${words[*]}'" >&2
        fi
        return 1
    fi
    line=${found[0]}
    if (( ${#found[@]} > 1 )); then
        keys=123456789abcdefghijklmnoprstuvwxyz # One key each, so there's no Enter to press
        if (( ${#found[@]} > ${#keys} )); then
            echo "proj: '${words[*]}' matches ${#found[@]}; add another word" >&2
            return 1
        fi
        keys=${keys:0:${#found[@]}}
        for line in "${!found[@]}"; do printf '  %s  %s\n' "${keys:line:1}" "$name${found[line]##*//}"; done >&2
        printf 'Which one? (q aborts) ' >&2 # Enter and Ctrl+C abort too
        _proj_key "$keys"
        echo "$REPLY" >&2
        [ "$REPLY" != q ] || return 1
        keys=${keys%"$REPLY"*} # The keys before it, as many as its place in the list
        line=${found[${#keys}]}
    elif [ "$guess" = closest ]; then
        echo "proj: closest to '${words[*]}' is ${line##*//}${run:+, so nothing was run}" >&2
        [ -z "$run" ] || return 1 # Too risky on a guess
    elif [ -n "$proj_files" ] && [ -z "$print" ]; then
        _proj_name "$name${line##*//}"
    fi
    line=${line/\/\///}
    [[ $line != /* ]] || base= line=${line#/} # A Windows one, from WSL
    if [ -n "$print" ]; then
        echo "$base/$line"
    elif [ -n "$run" ]; then
        _proj_run "$base/$line" "${command[@]}"
    elif [ -n "$proj_files" ]; then
        open "$base/$line"
    else
        cd -- "$base/$line"
    fi
}

_proj_name() { # Shows what's being opened or run in, apart from what that prints
    if [ -t 2 ]; then printf '\e[1;34m[%s]\e[m\n' "$1" # As the prompt shows folders
    else printf '[%s]\n' "$1"
    fi >&2
}

_proj_run() ( # Runs a command in a folder, or in a file's folder with the file as its last argument
    if [ -d "$1" ]; then cd -- "$1" || return
    else
        cd -- "${1%/*}/" || return
        set -- "$@" "./${1##*/}"
    fi
    shift
    eval "$(printf '%q ' "$@")" # As if typed there, so your aliases work
)

_proj_key() { # Waits for one of the keys in $1 and sets REPLY to it, or to q for q or Enter
    while :; do
        IFS= read -rsn1 REPLY || REPLY=q
        # Swallow arrow and function keys whole, as git_commit_key does
        if [ "$REPLY" = $'\e' ]; then
            IFS= read -rsn1 REPLY || REPLY=q
            if [[ $REPLY == [[O] ]]; then
                while IFS= read -rsn1 REPLY && [[ $REPLY != [@-~] ]]; do :; done
                continue
            fi
        fi
        case $REPLY in '' | [qQ]) REPLY=q; return ;; esac
        [[ $1 != *"$REPLY"* ]] || return 0
    done
}

# _proj_find <word>...: what proj, and :Proj in Vim, need to know, one per line:
# the projects folder's name in ~ (nothing at all without one), then how it
# matched, then the projects that fit best. How is an empty line, "closest" if it
# had to allow for typos, or "file" if some of the words are a file's, which it
# only tries with $proj_files set: then each project has a tab and its file after.
# Only files an editor can open count, unless $proj_files is "all". What to show of
# a project comes after a //, as in Web//Photo-Gallery (see _proj_short). In WSL, your
# Windows projects are there too, as full paths. Until then they only start with a /.
_proj_find() {
    local root= windows= dir line fits guess=
    # A pattern, not a plain name, gives the folder's real capitals where the system ignores
    # them (Windows, macOS). Where both can exist (Linux), projects wins.
    for dir in "$HOME"/[Pp]rojects; do
        [ -d "$dir" ] || continue
        [ -n "$root" ] && [ "${dir##*/}" != projects ] || root=$dir
    done
    if [ -n "$WSL_DISTRO_NAME" ]; then
        for dir in /mnt/c/Users/*/[Pp]rojects; do
            [ ! -d "$dir" ] || [ "$dir" -ef "$root" ] || windows=$dir # Not if yours is a link to it
        done
    fi
    [ -n "$root$windows" ] || return 1
    fits=$(_proj_match "$@")
    if [ -z "$fits" ] && [ -n "$proj_files" ]; then
        fits=$(_proj_files "$@")
        [ -z "$fits" ] || guess=file
    fi
    if [ -z "$fits" ]; then # Only now allow for typos
        guess=closest
        fits=$(_proj_closest "$@")
    fi
    dir=${root:-$windows}
    printf '%s\n%s\n' "${dir##*/}" "$guess"
    [ -n "$fits" ] || return 0
    [ -z "$windows" ] || fits=$(_proj_prefer <<< "$fits")
    _proj_short <<< "$fits" | while IFS= read -r line; do
        [[ $line != /* ]] || line=$windows$line
        printf '%s\n' "$line"
    done
}

# _proj_prefer: of the projects it reads, leaves out Windows ones with a Linux one's name
_proj_prefer() {
    awk -F '\t' '
        { line[NR] = $0; name[NR] = $1; sub(/.*\//, "", name[NR]) }
        !/^\// { linux[name[NR]] = 1 }
        END { for (n = 1; n <= NR; n++) if (line[n] !~ /^\// || !(name[n] in linux)) print line[n] }'
}

# _proj_short: puts a second / in each project it reads, before its name, or before
# as many folders as it takes to tell it from another there with the same name
_proj_short() {
    awk -F '\t' '
        function end(path, count,    folder, folders, i, short) { # Its last count folders
            folders = split(path, folder, "/")
            for (i = folders; i > 0 && i > folders - count; i--) short = "/" folder[i] short
            return substr(short, 2)
        }
        { line[NR] = $0; project[NR] = $1 }
        END {
            for (n = 1; n <= NR; n++) {
                short = end(project[n], count = 1)
                for (other = 1; other <= NR && short != project[n]; other++)
                    while (project[other] != project[n] && end(project[other], count) == short && short != project[n])
                        short = end(project[n], ++count)
                above = length(project[n]) - length(short)
                print substr(line[n], 1, above) (above ? "/" : "") substr(line[n], above + 1)
            }
        }'
}

# _proj_list <root> [<folder> <depth>]: each project's path within <root>. A
# project is a folder with a .git or any file in it; one with only folders, like
# Web, just groups them. It doesn't look inside a project, so big ones cost
# nothing. Run it in a subshell, since it sets shell options.
_proj_list() {
    local d f depth=${3:-1}
    shopt -s nullglob
    shopt -u dotglob failglob
    for d in "${2:-$1}"/*/; do
        d=${d%/}
        if [ ! -e "$d/.git" ]; then
            f=
            for f in "$d"/*; do [ ! -f "$f" ] || break; done
            if [ ! -f "$f" ]; then
                (( depth >= 5 )) || _proj_list "$1" "$d" $((depth + 1))
                continue
            fi
        fi
        printf '%s\n' "${d#"$1"/}"
    done
}

# _proj_all: every project, from _proj_find's folders, with a / before the Windows ones
_proj_all() (
    [ -z "$root" ] || _proj_list "$root"
    [ -z "$windows" ] || _proj_list "$windows" | sed 's|^|/|'
)

# _proj_match <word>...: the project that fits best, or all that tie.
# Every word has to match the project's name or a folder above it, and scores by
# how well: a name counts for more than a folder, and the start of a word in it
# for more than the middle. Capitals only break ties: Main fits Main better than
# main, but main fits both the same. With $partly set, it's instead every project that only
# some of the words match, its name among them: its score, path and other words.
_proj_match() (
    paths=()
    while IFS= read -r path; do paths+=("$path"); done < <(_proj_all)
    set -f # From here an unquoted variable splits into words, but not into file names
    typed=(${*//\// })
    words=("${typed[@]//[![:alnum:]]/}")
    joined=$(IFS=; echo "${words[*]}")
    [ -n "$joined" ] || return
    best=0 fits=()
    for path in "${paths[@]}"; do
        name=${path##*/} score=0 named= rest=
        # The name's words, split at punctuation and capitals: PhotoGallery is photo, gallery
        shopt -u nocasematch
        parts=${name//[![:alnum:]]/ }
        while [[ $parts =~ ^(.*[[:lower:][:digit:]])([[:upper:]].*)$ ]]; do
            parts="${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"
        done
        cased=0 # How many of the words with capitals it has just as typed
        for word in "${words[@]}"; do
            [[ $word != *[[:upper:]]* || ${path//[![:alnum:]\/]/} != *"$word"* ]] || (( cased += 1 ))
        done
        shopt -s nocasematch # For [[ ]], but not [ ]
        parts=($parts) plain= initials= starts=()
        for (( i = ${#parts[@]} - 1; i >= 0; i-- )); do # The name from each of its words on
            plain=${parts[i]}$plain initials=${parts[i]:0:1}$initials
            starts+=("$plain")
        done
        IFS=/
        above=(${path%"$name"})
        unset IFS
        for i in "${!words[@]}"; do
            word=${words[i]} points=0
            [ -n "$word" ] || continue
            if [[ $plain == "$word" ]]; then points=6
            elif [[ $plain == "$word"* ]]; then points=5
            elif _proj_starts "$word" "${starts[@]}"; then points=4
            elif [[ $plain == *"$word"* ]]; then points=2
            elif (( ${#word} > 1 )) && [[ $initials == "$word"* ]]; then
                points=1
                [[ $initials != "$word" ]] || points=2
            fi
            (( points == 0 )) || named=1
            for folder in "${above[@]}"; do
                plainer=${folder//[![:alnum:]]/}
                # Typed with its symbols, as in c++, a folder isn't just any c
                if [[ $folder == "${typed[i]}" && $word != "${typed[i]}" ]]; then more=6
                elif [[ $plainer == "$word" ]]; then more=3
                elif [[ $plainer == *"$word"* ]]; then more=1
                else more=0
                fi
                (( more <= points )) || points=$more
            done
            if (( points == 0 )); then
                [ -n "$partly" ] || continue 2
                rest+=" $word"
            fi
            (( score += points ))
        done
        if [ -n "$partly" ]; then
            [ -z "$named" ] || [ -z "$rest" ] ||
                printf '%s\t%s\t%s\n' $((score * 100 + cased)) "$path" "${rest# }"
            continue
        fi
        [[ $plain != "$joined" ]] || (( score += 50 )) # The whole name, as in "photo gallery"
        if [ "$name" = "$*" ] || [ "${path#/}" = "$*" ]; then (( score += 100 )); fi # Typed exactly
        (( score = score * 100 + cased ))
        if (( score > best )); then best=$score fits=("$path")
        elif (( score == best )); then fits+=("$path")
        fi
    done
    (( best == 0 )) || printf '%s\n' "${fits[@]}"
)

# _proj_files <word>...: the file that fits best, or all that tie, as its
# project, a tab and its path there. Some of the words have to match the project,
# and all the others the file, which scores as a project does. Of files that tie
# in the same project, the ones in the fewest folders win.
_proj_files() {
    local partly=1 score path rest dir
    _proj_match "$@" | while IFS=$'\t' read -r score path rest; do
        dir=$root/$path
        [[ $path != /* ]] || dir=$windows$path
        printf '\t%s\t%s\t%s\t%s\n' "$score" "$path" "$rest" "$dir"
        # From inside it, since Git Bash wouldn't convert a path with [ ] in it for Git
        (cd -- "$dir" && if [ -e .git ]; then
            command git -c core.quotePath=off ls-files --cached --others --exclude-standard
        else
            _proj_walk
        fi)
    done | _proj_rank
}

# _proj_rank: reads each project as a line with a tab before its score, path, words and
# folder, then its files a line each, and prints the best as _proj_files does
_proj_rank() {
    proj_files=$proj_files awk -F '\t' '
        /^\t/ { base = $2; project = $3; count = split($4, words, " "); dir = $5; next } # A project
        /\/$/ { next } # A repo inside it
        # Not text, so not for an editor
        ENVIRON["proj_files"] != "all" && tolower($0) ~ /\.(png|jpe?g|gif|ico|webp|avif|bmp|psd|mp[34]|wav|ogg|flac|m4a|mov|avi|mkv|webm|ttf|otf|woff2?|eot|zip|gz|7z|rar|tar|jar|pdf|docx?|xlsx?|pptx?|exe|dll|so|o|a|class|pyc|db|sqlite3?)$/ { next }
        {
            folders = split($0, folder, "/")
            name = folder[folders]
            while (match(name, /[[:lower:][:digit:]][[:upper:]]/))
                name = substr(name, 1, RSTART) " " substr(name, RSTART + 1)
            name = tolower(name)
            stem = name # The name without its extension, if it has one
            if (match(name, /.\.[^.]*$/)) stem = substr(name, 1, RSTART)
            gsub(/[^[:alnum:]]/, "", stem)
            gsub(/[^[:alnum:]]+/, " ", name)
            plain = $0
            gsub(/[^[:alnum:]\/]/, "", plain)
            starts = " " name # Where a word of the name can start
            gsub(/ /, "", name)
            total = base
            typed = ""
            for (w = 1; w <= count; w++) {
                word = tolower(words[w])
                typed = typed word
                if (word != words[w] && index(plain, words[w])) total++ # Its capitals fit too
                if (name == word || stem == word) points = 6
                else if (index(name, word) == 1) points = 5
                else if (index(starts, " " word)) points = 4
                else if (index(name, word)) points = 2
                else points = 0
                for (f = 1; f < folders; f++) {
                    above = tolower(folder[f])
                    gsub(/[^[:alnum:]]/, "", above)
                    if (above == word && points < 3) points = 3
                    else if (index(above, word) && points < 1) points = 1
                }
                if (!points) next
                total += points * 100
            }
            if (name == typed || stem == typed) total += 300 # All of it, as in "photo card"
            if (total < best || (total == best && (project in fits) && folders > fewest[project])) next
            # Git still lists a file you have deleted but not committed
            path = dir "/" $0
            if ((getline line < path) < 0) next
            close(path)
            if (total > best) {
                split("", fits)
                split("", order)
                found = 0
            }
            best = total
            if (!(project in fits)) order[++found] = project
            else if (folders < fewest[project]) fits[project] = ""
            fewest[project] = folders
            fits[project] = fits[project] project "\t" $0 "\n"
        }
        END { for (i = 1; i <= found; i++) printf "%s", fits[order[i]] }'
}

# _proj_here <word>...: for proj -o . and :Find in Vim, the files from here that
# fit best. Prints "here", or "many" for too many files to search, then the way
# up from here to where the files are (../ and so on, or an empty line), then the
# files.
_proj_here() {
    local words up= list limit=20000
    words=${*//\// }
    words=${words//[![:alnum:] ]/}
    if [ "$PWD" -ef "$HOME" ] && list=$(~/.local/scripts/dgit -c core.quotePath=off ls-files 2> /dev/null); then
        : # Your dotfiles, as git means dgit in ~
    elif up=$(command git rev-parse --show-cdup 2> /dev/null); then # The whole repo
        list=$(cd -- "./$up" && command git -c core.quotePath=off ls-files --cached --others --exclude-standard)
    else # What's below, but not in hidden folders or ones of downloaded or built files
        list=$(find . -type d \( -name '.?*' -o -name node_modules -o -name __pycache__ -o -name venv \) -prune \
            -o ! -type d -print 2> /dev/null | sed 's|^\./||' | head -n $((limit + 1)))
        if (( $(wc -l <<< "$list") > limit )); then
            echo many
            return
        fi
    fi
    printf 'here\n%s\n' "$up"
    [ -z "${words// /}" ] || printf '\t0\t\t%s\t%s\n%s\n' "$words" "./$up" "$list" | _proj_rank | cut -f 2-
}

# _proj_walk [<folder>/]: every file here and below, for a project without Git. Not in
# hidden folders, other repos or ones of downloaded or built files. Run it in a
# subshell, since it sets shell options.
_proj_walk() {
    local f
    shopt -s nullglob
    shopt -u dotglob failglob
    for f in "$1"*; do
        if [ -f "$f" ]; then printf '%s\n' "$f"
        elif [ -d "$f" ] && [ ! -e "$f/.git" ]; then
            case ${f##*/} in node_modules | __pycache__ | venv) ;; *) _proj_walk "$f/" ;; esac
        fi
    done
}

# _proj_starts <word> <text>...: does any of them start with the word?
_proj_starts() {
    local word=$1 text
    shift
    for text; do [[ $text != "$word"* ]] || return 0; done
    return 1
}

# _proj_closest <word>...: for when nothing matches, the project whose
# words take the fewest slips to match, or all that tie. A slip is a letter
# missing, extra, wrong or swapped with the next: 1 is allowed in 3 to 5
# letters, 2 in 6 to 8, and 3 in more. Skipped letters (glry) work too.
_proj_closest() {
    _proj_all | awk '
        BEGIN {
            typed = tolower(ARGV[1])
            ARGV[1] = ""
            gsub("/", " ", typed)
            gsub(/[^[:alnum:] ]/, "", typed)
            count = split(typed, words, " ")
        }
        {
            # The words of the whole path; those from "named" on are the name
            folders = split($0, folder, "/")
            total = parts = 0
            initials = name = ""
            for (f = 1; f <= folders; f++) {
                if (f == folders) named = parts + 1
                text = folder[f]
                while (match(text, /[[:lower:][:digit:]][[:upper:]]/))
                    text = substr(text, 1, RSTART) " " substr(text, RSTART + 1)
                text = tolower(text)
                gsub(/[^[:alnum:]]+/, " ", text)
                n = split(text, piece, " ")
                for (p = 1; p <= n; p++) part[++parts] = piece[p]
            }
            for (p = named; p <= parts; p++) {
                initials = initials substr(part[p], 1, 1)
                name = name part[p]
            }
            for (w = 1; w <= count; w++) {
                cost = closest(words[w])
                if (cost < 0) next
                total += cost
            }
            if (!count || (best != "" && total > best)) next
            if (best == "" || total < best) fits = ""
            best = total
            fits = fits $0 "\n"
        }
        END { printf "%s", fits }

        # How far the word is from the nearest part of the path, or -1 for too far:
        # 10 a slip, plus a little for a match in a folder, or only part of the name
        # or of a word
        function closest(word,    len, allowed, low, first, p, k, text, above, ends, size, i, j, c, slips, cost, row) {
            len = length(word)
            first = substr(word, 1, 1)
            allowed = len < 3 ? 0 : len < 6 ? 1 : len < 9 ? 2 : 3
            low = -1
            if (index(name, word) || (len > 1 && index(initials, word) == 1)) low = 6
            for (p = 1; p <= parts; p++) {
                # The path from this word on, run together, with where its words end
                text = ""
                above = 0
                split("", ends)
                for (k = p; k <= parts && length(text) < len + allowed; k++) {
                    text = text part[k]
                    ends[length(text)] = 1
                    if (k < named) above = length(text)
                }
                size = length(text)
                if (size > len + allowed) size = len + allowed
                for (j = 0; j <= size; j++) row[0, j] = j
                for (i = 1; i <= len; i++) {
                    row[i, 0] = i
                    c = substr(word, i, 1)
                    for (j = 1; j <= size; j++) {
                        slips = row[i - 1, j - 1] + (c != substr(text, j, 1))
                        if (row[i - 1, j] + 1 < slips) slips = row[i - 1, j] + 1
                        if (row[i, j - 1] + 1 < slips) slips = row[i, j - 1] + 1
                        if (i > 1 && j > 1 && c == substr(text, j - 1, 1) &&
                            substr(word, i - 1, 1) == substr(text, j, 1) && row[i - 2, j - 2] + 1 < slips)
                            slips = row[i - 2, j - 2] + 1
                        row[i, j] = slips
                    }
                }
                for (j = 1; j <= size; j++) {
                    slips = row[len, j]
                    if (slips > allowed) continue
                    # Too weak to trust: 3 letters against part of a word, or a wrong
                    # first letter in a short word or on top of another slip
                    if (slips && len < 4 && !(j in ends)) continue
                    if (first != substr(text, 1, 1) && (len < 5 || slips > 1)) continue
                    cost = slips * 10 + ((j in ends) ? 0 : 1)
                    if (j <= above) cost += 3
                    else if (p != named || j != length(name)) cost += 2
                    if (low < 0 || cost < low) low = cost
                }
                if (p >= named && len > 2 && (low < 0 || low > 25) && first == substr(part[p], 1, 1)) {
                    text = ""
                    for (k = p; k <= parts; k++) text = text part[k]
                    for (i = 1; i <= len && (j = index(text, substr(word, i, 1))); i++) text = substr(text, j + 1)
                    if (i > len) low = 25
                }
            }
            return low
        }' "$*"
}
