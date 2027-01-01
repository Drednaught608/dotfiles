# Git Functions

git() { # Allows for dgit to trigger when in home directory
    # On Windows, Ctrl+C in the commit editor is also reported as having interrupted git.exe, so
    # Bash prints a blank line and drops the rest of the command line. A subshell takes that instead.
    if [[ "$1" = "commit" && "$BASH_SUBSHELL" -eq 0 ]] && [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then
        ( git "$@" )
    # Bare "git", "git --help" and "git -h" are about git itself, so they never go to dgit
    elif [[ "$PWD" = "$HOME" && $# -gt 0 && "$1" != "--help" && "$1" != "-h" && "$1" != "clone" && "$1" != "config" ]] &&
        command -v dgit &> /dev/null; then
        command dgit "$@"
    else
        command git "$@"
    fi
}

git_status() {
    git status -sbuall
}
git_branches() {
    git branch -avv --color=always | grep -v -- ' -> '
}
git_diff() { # What git_commit would commit: what's staged, or, if nothing is, every change and new file
    local record path index status oid= skip= staged= base=HEAD new=() conflicts=()
    # One call: "# branch.oid <commit>" ("(initial)" before the first commit), then "1 XY ..." /
    # "2 XY ..." changed (X staged, Y unstaged), "u ..." conflict, "? path" new (a new folder as "folder/")
    while IFS= read -r -d '' record; do
        if [ -n "$skip" ]; then skip=; continue; fi # The old path that follows a rename
        case $record in
            '# branch.oid '*) oid=${record#'# branch.oid '} ;;
            [12]' '*)
                [ "${record:2:1}" = . ] || staged=1
                [ "${record:0:1}" = 1 ] || skip=1 ;;
            'u '*) conflicts+=(":(top,literal)${record#* * * * * * * * * * }") ;;
            '? '*) new+=(":(top,literal)${record:2}") ;;
        esac
    done < <(git status --porcelain=v2 -z --branch --untracked-files=normal 2> /dev/null)
    if [ -z "$oid" ]; then
        echo "Not in a Git repository."
        return 1
    elif (( ${#conflicts[@]} )); then # A merge, rebase or stash stopped at conflicts: just those
        echo "Conflict resolution in progress: showing only the conflicted files."
        git --no-pager diff HEAD -- "${conflicts[@]}"
        return
    elif [ -n "$staged" ]; then
        git --no-pager diff --staged
        return
    fi
    # Nothing staged: every change. No commits yet: compared with nothing at all.
    [ "$oid" = '(initial)' ] && base=$(git hash-object -t tree --stdin < /dev/null)
    if (( ${#new[@]} == 0 )); then
        git --no-pager diff "$base"
        return
    fi
    # New files (not ignored ones) show too: marked as to be added, in a copy of the staging area
    # kept next to it, so the real one is left as it is. (In ~, dgit sees no new files.)
    # Absolute, and in Git's own form (C:/... on Windows): Git Bash converts a /c/... path it
    # passes to Git, but not one with [ ] in it, as in a folder named [AI]
    path=$(git rev-parse --path-format=absolute --git-path index) || return
    index=$path.git_diff
    if [ -e "$path" ]; then cp "$path" "$index"; else rm -f "$index"; fi && # None yet: Git starts one
        printf '%s\0' "${new[@]}" > "$index.paths" && # A file, not a pipe: saves a subshell
        GIT_INDEX_FILE=$index git add --intent-to-add --pathspec-from-file="$index.paths" --pathspec-file-nul &&
        GIT_INDEX_FILE=$index git --no-pager diff "$base"
    status=$?
    rm -f "$index" "$index.paths"
    return $status
}

git_fetch() { # Fetches, and follows a remote's HEAD (its default branch) if that changed there
    local line status copy=${TMPDIR:-/tmp}/git_fetch.$$ progress=()
    [ -t 2 ] && progress=(--progress) # Its output goes through tee, so ask for the meter a screen gets
    # For this fetch only, never saved: Git says when a remote's HEAD differs from ours (Git 2.48+).
    # The output shows as it comes, and tee keeps a copy to look for that in afterwards.
    git -c fetch.followRemoteHEAD=warn -c advice.fetchRemoteHEADWarn=false fetch "${progress[@]}" 2>&1 |
        tee "$copy" >&2
    status=${PIPESTATUS[0]}
    while IFS= read -r line; do
        if [[ $line =~ ^\'HEAD\'\ at\ \'(.+)\'\ is\ \'(.+)\',\ but\ we\ have\ \'(.+)\'\ locally\.$ ]]; then
            git remote set-head "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" > /dev/null &&
                echo "${BASH_REMATCH[1]}/HEAD: ${BASH_REMATCH[3]} -> ${BASH_REMATCH[2]}"
        fi
    done < "$copy"
    rm -f "$copy"
    return $status
}

git_sync() { # Pushes when you have unpushed commits, otherwise pulls. After an amend, offers to force push it, or to reset to it elsewhere
    local out gitdir head= upstream= op= branch remote amended= ahead=0 behind=0
    # One call: the repo's folder, then HEAD's commit and its upstream's. With no upstream yet (or
    # no commits, or no branch) it fails, after the folder: then only that is used.
    if out=$(git rev-parse --git-dir HEAD '@{upstream}' 2> /dev/null); then
        head=${out#*$'\n'} upstream=${head#*$'\n'} head=${head%%$'\n'*}
    fi
    gitdir=${out%%$'\n'*}
    if [ -z "$gitdir" ]; then
        echo "Not in a Git repository."
        return 1
    fi
    # Mid-operation, pushing or pulling only gets in the way (and Git's hints mid-rebase mislead)
    if [ -d "$gitdir/rebase-merge" ] || [ -d "$gitdir/rebase-apply" ]; then op=rebase
    elif [ -e "$gitdir/MERGE_HEAD" ]; then op=merge
    elif [ -e "$gitdir/CHERRY_PICK_HEAD" ]; then op=cherry-pick
    elif [ -e "$gitdir/REVERT_HEAD" ]; then op=revert
    fi
    if [ -n "$op" ]; then
        echo "A $op is in progress; finish it first."
        return 1
    fi
    if [ -z "$upstream" ]; then
        git push # No upstream yet, so push sets one up (push.autoSetupRemote)
        return
    fi
    # How many commits HEAD and its upstream each have that the other lacks, from what was last fetched (no network)
    [ "$head" = "$upstream" ] || read -r ahead behind <<< "$(git rev-list --left-right --count "$head...$upstream")"
    if (( ahead == 0 )); then
        # Nothing of yours to push, so pull, in its two steps
        git fetch && upstream=$(git rev-parse '@{upstream}') || return
        if [ "$head" = "$upstream" ]; then
            echo "Already up to date."
            return
        elif git merge-base --is-ancestor "$head" "$upstream"; then
            git merge --ff-only '@{upstream}'
            return
        fi
        amended=there # What you have was all on the remote, and now isn't
    elif (( behind == 0 )); then
        git push
        return
    fi
    # Each has commits the other lacks. If one side's were all on the other before, they were
    # replaced there (amended or rebased); if not, both are new, and that's for you to sort out.
    branch=$(git rev-parse --abbrev-ref HEAD) remote=$(git rev-parse --abbrev-ref '@{upstream}')
    if [ -z "$amended" ]; then
        if git_had "$branch" "$upstream"; then amended=here
        elif git_had "$remote" "$head"; then amended=there
        fi
    fi
    echo "Only on $branch:"
    git --no-pager log --oneline -n 10 "$upstream..$head"
    echo "Only on $remote:"
    git --no-pager log --oneline -n 10 "$head..$upstream"
    case $amended in
        here) printf '%s was amended here. Force push it, with lease? [y/n] ' "$branch" ;;
        there) printf '%s was amended elsewhere. Reset %s to it? [y/n] ' "$remote" "$branch" ;;
        *)
            echo "Both have new commits, so nothing was changed. Merge or rebase them yourself."
            return 1 ;;
    esac
    git_commit_key
    echo "$REPLY"
    if [[ $REPLY != [yY] ]]; then
        echo "Aborted, nothing changed."
        return 1
    elif [ "$amended" = here ]; then
        # The remote refuses if it has changed since the last fetch, and Git if that brought in new commits
        git push --force-with-lease --force-if-includes && return
        echo "If $remote has changed, git_fetch and try again."
        return 1
    else
        git checkout -B "$branch" "$upstream" # A reset that keeps uncommitted changes, or stops if they're in the way
    fi
}
git_had() { # Whether branch $1 ever had commit $2, by this repo's record of where it's been (its reflog)
    local been first out
    been=$(git reflog show --format=%H "$1" -- 2> /dev/null) && [ -n "$been" ] || return
    first=$(git rev-parse -q --verify "$1@{$(printf '%s\n' "$been" | wc -l | tr -d ' ')}" 2> /dev/null) # Where it was before the oldest entry
    out=$(printf '%s\n' "$2" "^${been//$'\n'/$'\n^'}" ${first:+"^$first"} | git rev-list -n 1 --stdin) && [ -z "$out" ]
}

git_log() { # git_log [count]: the last count commits; by default 11, or as many as fit on screen
    # --first-parent: a merge shows as its one commit, without the commits it brought in
    # Label commits with HEAD, branches, tags and the stash only: not a remote's HEAD, nor refs
    # other tools keep (refs/git-undo-redo/...)
    local labels=(--decorate-refs=HEAD --decorate-refs=refs/heads/ --decorate-refs=refs/remotes/
        --decorate-refs=refs/tags/ --decorate-refs=refs/stash --decorate-refs-exclude='refs/remotes/*/HEAD')
    if [ -n "$1" ]; then
        git --no-pager log --oneline -n "$1" --first-parent "${labels[@]}"
        return
    fi
    local out line plain wide prompt rows cols room used shown=0 esc=$'\e\[[0-9;]*m'
    if [ ! -t 1 ]; then # Not printing to a screen, so nothing to fit
        git --no-pager log --oneline -n 11 --first-parent "${labels[@]}"
        return
    fi
    # Captured, so ask for what Git only gives a screen: colors and the branch labels
    out=$(git --no-pager log --oneline -n 11 --first-parent --color=always --decorate "${labels[@]}") || return
    rows=${LINES:-$(tput lines 2> /dev/null)} cols=${COLUMNS:-$(tput cols 2> /dev/null)}
    rows=${rows:-999} cols=${cols:-999}
    # The prompt as shown, to measure the rows it takes (Bash 4.4 or newer; else one row)
    prompt=
    if (( BASH_VERSINFO[0] > 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] >= 4) )); then
        prompt=${PS1@P}
        # Without what its \[ \] hide: colors and the window's title
        while [[ $prompt == *$'\001'*$'\002'* ]]; do prompt=${prompt%%$'\001'*}${prompt#*$'\002'}; done
    fi
    # Room left once the command's line (the prompt and " git_log") and the next prompt are counted;
    # a prompt that just fills its row puts the cursor on another
    room=$(( rows - (${#prompt} + 8 + cols - 1) / cols - (${#prompt} / cols + 1) ))
    while IFS= read -r line; do
        plain=$line # Without its colors, to measure; a line wider than the screen takes more rows
        while [[ $plain =~ $esc ]]; do plain=${plain/"${BASH_REMATCH[0]}"/}; done
        wide=${plain//[[:ascii:]]/} # Emoji and such are two columns wide, so count these twice
        used=$(( (${#plain} + ${#wide} + cols - 1) / cols ))
        (( used > 0 )) || used=1
        (( shown > 0 && used > room )) && break # Always at least one
        printf '%s\n' "$line"
        (( room -= used, shown++ ))
    done <<< "$out"
}

git_tracked() { # Toggles staging between "every change to tracked files" and empty; new files you added stay staged
    local status branch gitdir
    # One call: "# branch.head <name>", then a line per change: "1 XY ..." / "2 XY ..."
    # (X staged, Y unstaged, "." neither), "u ..." conflict, "? path" untracked
    if ! status=$(git status --porcelain=v2 --branch --untracked-files=normal 2> /dev/null); then
        echo "Not in a Git repository."
        return 1
    fi
    branch=${status#*'# branch.head '}
    branch=${branch%%$'\n'*}
    [[ $branch == '(detached)' ]] && branch='detached HEAD'
    branch="* "$'\e[32m'"$branch"$'\e[m' # git branch's current-branch green

    if [[ $status == *$'\nu '* ]]; then
        echo "$branch Conflicts to resolve first; staging left alone."
        return 1
    fi
    if [[ $status == *$'\n'[12]' '?[!.]' '* ]]; then # Tracked changes not staged yet: stage them, keeping the rest
        git add --update && echo "$branch Staged all tracked files."
    elif [[ $status == *$'\n'[12]' '[!.]* ]]; then # Everything is staged already: unstage it all, new files too
        # "git reset" also forgets a merge, cherry-pick or revert in progress; never do that from a toggle
        gitdir=$(git rev-parse --git-dir) || return
        if [ -e "$gitdir/MERGE_HEAD" ] || [ -e "$gitdir/CHERRY_PICK_HEAD" ] || [ -e "$gitdir/REVERT_HEAD" ]; then
            echo "$branch A merge, cherry-pick or revert is in progress; staging left alone."
            return 1
        fi
        git reset --quiet && echo "$branch Unstaged all files."
    elif [[ $status == *$'\n'[12?]' '* ]]; then # Only untracked files
        echo "$branch No changes to tracked files."
    else
        echo "$branch Working tree clean."
    fi
}

git_flagged() { # True if path $1 looks like a secret or junk. Sets REPLY to what to list (the path, or the junk
    # folder it is in) and kind to "secret" or "junk"; the caller declares kind as a local.
    local part rest=$1 folder=
    # A file inside a junk folder, at any depth, is listed as that folder (the outermost, if several)
    while [[ $rest == */* ]]; do
        part=${rest%%/*} rest=${rest#*/} folder+=$part/
        case $part in
            node_modules|__pycache__|.venv|venv|*.egg-info|.ipynb_checkpoints) ;; # JavaScript and Python
            .terraform|xcuserdata|.vs|.*cache) ;; # Terraform, Xcode, Visual Studio, any hidden cache
            .idea|cmake-build-*) ;; # JetBrains IDEs (cmake-build-*: CLion's builds)
            CMakeFiles) ;; # CMake run in the source folder rather than a build folder (and CMakeCache.txt below)
            *) continue ;;
        esac
        REPLY=$folder kind=junk
        return
    done
    REPLY=$1
    case ${1##*/} in
        .env.example|.env.sample|.env.template|.env.dist) return 1 ;; # Meant to be committed
        .env|.env.*|*.pem|*.key|*.p8|*.p12|*.pfx|*.ppk|*.jks|*.keystore) kind=secret ;; # Keys and certificates
        id_rsa|id_ecdsa|id_ed25519|.netrc|.git-credentials|credentials.json|secrets.*) kind=secret ;; # SSH keys, logins
        *.tfstate|*.tfstate.*) kind=secret ;; # Terraform state: secrets in plain text
        .DS_Store|Thumbs.db|desktop.ini) kind=junk ;; # Left by macOS and Windows
        *.pyc|*.log|.*cache|tags|CMakeCache.txt) kind=junk ;; # Left by tools
        .*.sw?|*~|*.tmp|*.bak|*.orig) kind=junk ;; # Left by editors and merges
        *) return 1 ;;
    esac
}

git_commit_key() { # Waits for one of git_commit's prompt keys and sets REPLY to it (^Q for Ctrl+Q); 1 and 2 count only if $1 is set
    while :; do
        IFS= read -rsn1 REPLY || REPLY=q
        # Arrow and function keys send Esc, then "[" or "O", then more, ending in a letter or "~".
        # Swallow the whole sequence, or its last letter (Up ends in "A") would count as an answer.
        if [ "$REPLY" = $'\e' ]; then
            IFS= read -rsn1 REPLY || REPLY=q
            if [[ $REPLY == [[O] ]]; then
                while IFS= read -rsn1 REPLY && [[ $REPLY != [@-~] ]]; do :; done
                continue
            fi
        fi
        case $REPLY in
            [yYnNaAqQ]) return ;;
            [12]) [ -z "$1" ] || return 0 ;;
            $'\x11') REPLY=^Q; return ;;
        esac
    done
}

git_commit() { # Commits what you staged, or everything if nothing is staged, offering to leave out secrets and junk
    # git_commit [message]: with a message, commits with it instead of opening the editor
    local record path key kind i color status old_trap tty_state skip= any= staged= conflict= without= tree= branch=
    local message=()
    (( $# )) && message=(-m "$1")
    local last_new= last_added= red= yellow= off= both= keep=
    local new=() new_kinds=() added=() added_kinds=() added_paths=() added_path_kinds=()
    local found=() kinds=() excludes=() remove=()
    # One call: "# branch.head <name>", then "? path" untracked, "1 XY ... path" / "2 XY ... path"
    # changed (X staged, Y unstaged), "u ..." conflict
    while IFS= read -r -d '' record; do
        if [ -n "$skip" ]; then skip=; continue; fi # The old path that follows a rename
        [[ $record == '# '* ]] || any=1
        case $record in
            '# branch.head '*) branch=${record#'# branch.head '} ;;
            '? '*)
                if git_flagged "${record:2}" && [ "$REPLY" != "$last_new" ]; then
                    new+=("$REPLY"); new_kinds+=("$kind"); last_new=$REPLY
                fi ;;
            [12]' '*)
                [ "${record:2:1}" = . ] || staged=1
                [ "${record:0:1}" = 1 ] || skip=1
                path=${record#* * * * * * * * }
                if [ "${record:2:1}" = A ] && git_flagged "$path"; then # Only files this commit would add
                    added_paths+=("$path"); added_path_kinds+=("$kind")
                    [ "$REPLY" = "$last_added" ] || { added+=("$REPLY"); added_kinds+=("$kind"); last_added=$REPLY; }
                fi ;;
            'u '*) conflict=1 ;;
        esac
    done < <(git status --porcelain=v2 -z --branch --untracked-files=all 2> /dev/null)
    # A conflict, or not a repo (no branch line): Git says so itself
    if [ -n "$conflict" ] || [ -z "$branch" ]; then git commit "${message[@]}"; return; fi
    if [ -z "$any" ]; then
        [[ $branch == '(detached)' ]] && branch='detached HEAD'
        echo "* "$'\e[32m'"$branch"$'\e[m'" Nothing to commit." # As git_tracked shows the branch
        return 0
    fi

    if [ -n "$staged" ]; then
        found=("${added[@]}"); kinds=("${added_kinds[@]}")
    else
        found=("${new[@]}"); kinds=("${new_kinds[@]}")
    fi
    if (( ${#found[@]} )); then
        # Secrets first in red, then junk in yellow; colors only when printing to a terminal
        [ -t 1 ] && red=$'\e[31m' yellow=$'\e[33m' off=$'\e[m'
        echo "Potentially unwanted files detected:"
        # With both groups found, each label says its key: 1 or 2 keeps that group and excludes only the other
        [[ " ${kinds[*]} " == *" secret "* && " ${kinds[*]} " == *" junk "* ]] && both=1
        for kind in secret junk; do
            [[ " ${kinds[*]} " == *" $kind "* ]] || continue
            if [ "$kind" = secret ]; then
                color=$red
                echo "[Secrets]${both:+ (press 1 to keep)}"
            else
                color=$yellow
                echo "[Junk]${both:+ (press 2 to keep)}"
            fi
            for i in "${!found[@]}"; do
                [ "${kinds[i]}" != "$kind" ] || printf '  %s%s%s\n' "$color" "${found[i]}" "$off"
            done
        done
        printf 'Exclude from this commit? [y/n] (a/q aborts) ' # Ctrl+Q and Ctrl+C abort too
        # The terminal keeps Ctrl+Q for itself (flow control); turn that off while asking, so it gets here
        tty_state=$(stty -g 2> /dev/null) && stty -ixon
        # Ctrl+C only leaves git_commit_key, so the terminal is put back below whichever key ends the wait.
        # It does nothing in the instant before or after that call, where "return" would leave git_commit.
        old_trap=$(trap -p INT)
        trap '[ "${FUNCNAME[0]}" != git_commit_key ] || { REPLY=^C; return; }' INT
        git_commit_key "$both"
        eval "${old_trap:-trap - INT}"
        [ -z "$tty_state" ] || stty "$tty_state"
        key=$REPLY
        echo "$key"
        case $key in
            [yY]) without=1 ;;
            1) without=1 keep=secret ;; # Exclude only the junk
            2) without=1 keep=junk ;; # Exclude only the secrets
            [nN]) ;;
            *) echo "Aborted, nothing changed."; return 1 ;;
        esac
    fi

    # From here staging changes. Ctrl+C would stop this function along with Git and leave
    # it changed, so trap it: Git still stops, and the steps that put staging back still run.
    old_trap=$(trap -p INT)
    trap : INT
    if [ -n "$staged" ]; then # Only what you staged; nothing more gets added
        if [ -n "$without" ]; then
            for i in "${!added_paths[@]}"; do # Everything flagged, minus the group being kept
                [ "${added_path_kinds[i]}" = "$keep" ] || remove+=("${added_paths[i]}")
            done
            # These are all new files, so unstaging them takes them out of the commit. git reset,
            # not git rm --cached: in a subfolder, git rm refuses a list of paths given this way.
            tree=$(git write-tree) &&
                printf ':(top,literal)%s\0' "${remove[@]}" |
                git reset --quiet --pathspec-from-file=- --pathspec-file-nul
        fi && git commit "${message[@]}"
        status=$?
        if (( status )) && [ -n "$tree" ]; then
            git read-tree "$tree" # Back to exactly what you had staged
        fi
    else # Nothing staged: stage everything, as "git add --all" would
        if [ -n "$without" ]; then
            for i in "${!found[@]}"; do # Everything flagged, minus the group being kept
                [ "${kinds[i]}" = "$keep" ] || excludes+=(":(top,literal,exclude)${found[i]}")
            done
            git add --all -- ':/' "${excludes[@]}"
        else
            git add --all
        fi && git commit "${message[@]}"
        status=$?
        if (( status )); then
            git reset --quiet # Back to nothing staged, as it was
        fi
    fi
    eval "${old_trap:-trap - INT}" # Ctrl+C behaves as it did before
    return $status
}
