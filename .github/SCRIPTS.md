# Scripts

**Installing and using the dotfiles:** [README.md](README.md)

The scripts that come with the dotfiles live in [`~/.local/scripts`](../.local/scripts), which `.bashrc` puts on your `PATH`. Each one prints its own usage with `--help`. Shell functions live in [`~/.local/bash`](../.local/bash), which `.bashrc` loads.

- [dgit](#dgit): the dotfiles repo
- [install.sh](#installsh): set up a new machine
- [update_setup](#update_setup): redo the setup after installing
- [update_ssh](#update_ssh): the SSH key
- [update_vim](#update_vim): the Vim plugins
- [update_terminal](#update_terminal): Windows Terminal's settings and the fonts
- [deps](#deps): the programs these dotfiles use, and what's missing
- [snip](#snip): file snippets for new projects
- [send](#send): send files to your devices with Taildrop
- [hum](#hum): keep your speakers or headphones awake
- [proj](#proj): go to one of your projects
- [open](#open): open files, folders and links in their apps
- [Git keys and functions](#git-keys-and-functions)
- [Other shell additions](#other-shell-additions)

## dgit

[`dgit`](../.local/scripts/dgit) (Dotfiles Git) runs Git against your home folder. Its repo is a bare one in `~/.local/share/dgit` (or `$DGIT_DIR`), with `$HOME` as the work tree.

```bash
dgit init            # create the repo
dgit clone <url>     # clone dotfiles and check them out into $HOME
dgit add <path>...   # start tracking files (everything else is ignored)
dgit <git args...>   # any other git command, run against $HOME
dgit test            # run dgit's test suite
```

Everything in `$HOME` is ignored unless you add it, so `dgit status` shows only the files you track. Adding a file is the opt-in, so `dgit add` stages it even past an ignore rule. Paths can be relative or absolute, but any path outside `$HOME` is refused, and so is `$HOME` itself. In your home folder, plain `git` runs `dgit` (see [Git keys and functions](#git-keys-and-functions)).

On Windows, Git records every new file as not executable, so `dgit add` marks new ones that start with `#!` as executable, and says so. Use `dgit add --chmod=-x` for one that shouldn't be.

It refuses anything that could reach all of `$HOME`:
- `dgit clean`, and `dgit stash --all`.
- `dgit add -A` stages only edits and deletions of files you already track.
- `dgit rm` won't delete a file that belongs to another project's Git repo in your home folder; it only stops tracking it (`dgit rm --cached`).

It also never overwrites a file you have that the repo doesn't track:
- `dgit clone` writes out only the files missing here, then lists the ones where yours differ, to review with `dgit diff`.
- `dgit pull`, `checkout`, `merge` and the like stop rather than replace an untracked or ignored file.

A shell alias (`!...` in `.gitconfig`) runs without the repo, as it could run anything.

`dgit test` runs its test suite against throwaway home folders in a temp folder. It runs `dgit` with the Bash you start it with, so on a Mac `/bin/bash ~/.local/scripts/dgit test` tests it under the built-in Bash 3.2. Section times come from Bash 5's clock, or from `perl` on older Bash, or in whole seconds if there's no `perl`.

## install.sh

[`install.sh`](install.sh) sets up a new machine (see the [README](README.md#install) for the command):

1. Downloads `dgit` to `~/.local/scripts/dgit`.
2. Runs `dgit clone https://github.com/Drednaught608/dotfiles.git`, then `dgit reset --hard origin/main` so `$HOME` matches the repo exactly.
3. Switches `origin` to `git@github.com:Drednaught608/dotfiles.git` for pushing.
4. Runs [`update_setup`](#update_setup).

Before the reset, any existing file that would be overwritten is copied to `~/.local/share/dotfiles/backup-<timestamp>/`, and an existing dgit repo is moved there too, not deleted.

It's for a new machine: on one already set up, it would reset your dotfiles to the last push.

## update_setup

[`update_setup`](../.local/scripts/update_setup) redoes the setup that follows installing, for example after changing the fonts. It's safe to run any time, and never touches the dotfiles repo or your files in it:

1. [`update_ssh`](#update_ssh) on your existing `~/.ssh/id_ed25519`, or, if there isn't one, `update_ssh --derive` to create it from your master password.
2. [`update_vim`](#update_vim), which installs and updates the Vim plugins.
3. [`update_terminal`](#update_terminal), which installs the fonts and, on Windows, makes Windows Terminal use the dotfiles settings.
4. On Windows with AutoHotkey installed, [`shortcuts.ahk`](../.config/autohotkey/shortcuts.ahk), which also makes itself start with Windows.
5. [`deps`](#deps), which reports any programs you're missing.

To redo just one step, run that script instead.

## update_ssh

[`update_ssh`](../.local/scripts/update_ssh) sets up the SSH key that pulling and pushing need. Either copy your key pair (`id_ed25519` and `id_ed25519.pub`) into `~/.ssh` and run `update_ssh`, or derive the key from your master password:

```bash
update_ssh                   # fix permissions and check the key
update_ssh --derive          # create the key from your master password
update_ssh --derive --force  # same, replacing a different existing key
update_ssh --server          # install and turn on an SSH server, key-only; if one is running, offer to turn it off
```

The same password always gives the same key, on any machine, so there's nothing to copy. If `~/.ssh/id_ed25519` is already a different key, `--derive` refuses to touch it; `--force` replaces it, keeping the old one as `id_ed25519.old-<timestamp>`.

The key's 32-byte Ed25519 seed is PBKDF2-HMAC-SHA512 of the password, with 3,000,000 iterations and, as salt, the first 8 bytes of SHA-256 of `dgit ssh v1 Drednaught608`. Any tool that computes that recovers the key. Those values are fixed for good, and `update_ssh` checks a known answer before every derive, so a changed `openssl` can't quietly produce a different key. The password is passed to `openssl` on stdin, never as an argument. Your public key is published on GitHub, so anyone can try guesses offline: use a long password. On macOS, `--derive` needs OpenSSL 3 installed (the built-in `openssl` is LibreSSL); otherwise copy in an existing key.

`update_ssh` sets `~/.ssh` permissions so ssh accepts the key: `700` for the directory, `600` for private keys and `config`, and `644` for `.pub` and `known_hosts`. On Windows it also sets owner-only ACLs with `icacls`, which Windows OpenSSH requires. Then it checks that the key authenticates to GitHub. If GitHub doesn't accept it, it tells you the key is either the wrong one (for a derived key, a mistyped password) or a new one, and prints the public key to add at <https://github.com/settings/keys>, as both an Authentication and a Signing key.

The keys allowed to log in to a machine over SSH are in [`~/.ssh/authorized_keys`](../.ssh/authorized_keys), one per line, as the text of each `.pub` file; the end of each line is a comment saying whose key it is. It's part of the dotfiles, and the SSH server reads it there by default, so on Linux and macOS a key you add or remove works on each machine as soon as it pulls. A key added another way (by `ssh-copy-id`, say) shows up as a change to commit.

`update_ssh --server` deals with the SSH server and nothing else. If one is installed, on or off, and its setup (below) isn't up to date, it brings it up to date without asking, and that's all; run it again to turn the server on or off. Once it's up to date, or if there's no server, it asks, with `[y/n]`, depending on what's here:

| Here | It asks |
|---|---|
| A server is running (something answers on port 22) | `Turn it off?` Yes stops it and keeps it from starting with the computer, but leaves it installed. |
| A server is installed, but off | `Turn it on?` |
| No server | `Install one and turn it on?` |

Turning one on sets it to start with the computer, then sets it up as below: key-only, reading your keys. What that installs or turns on:

- **Windows:** the OpenSSH Server feature, its `sshd` service, and two firewall rules for port 22: from anyone on a Private network (your home network, so you can still connect by its local name if Tailscale is down), and from Tailscale's addresses on any network. Strangers on Public networks, like café Wi-Fi, can't reach it. That relies on your home network being set to Private (Settings > Network & internet > your connection).
- **macOS:** Remote Login, with `launchctl`, since `systemsetup` would need your terminal app to have Full Disk Access. If that fails, turn on Remote Login in System Settings > General > Sharing.
- **Linux:** the `openssh-server` package (`openssh` on Arch), through `apt`, `dnf` or `pacman`, and its systemd service. Another package manager, or no systemd, is an error that says to install it yourself.

The SSH server's setup:

- **Key-only logins.** Once there's a key to log in with, the server is set never to accept a password (`PasswordAuthentication no`, `KbdInteractiveAuthentication no`). On Linux and macOS that's a file of its own, `/etc/ssh/sshd_config.d/01-dotfiles-keys-only.conf`, written with `sudo`; on Windows it's the first lines of `C:\ProgramData\ssh\sshd_config`. It's only written when it isn't in place already, and the server's own check (`sshd -t`) has to pass first, or the change is undone. (That check needs the server's host keys, so if it has never run and has none, they're made.) Then the running server is reloaded (on macOS, which starts the server for each login, there's nothing to reload). If `sshd_config` doesn't read `sshd_config.d`, it tells you the line to add.
- **Linux and macOS:** the server ignores your keys if your home folder can be written by others, so that's fixed, and on SELinux systems `~/.ssh` is relabelled. It also refuses every login if your login shell no longer exists, so `update_ssh` warns you if so; changing it with `chsh` is up to you.
- **Windows:** for an account in the Administrators group, the server reads `C:\ProgramData\ssh\administrators_authorized_keys` instead (as its `sshd_config` says by default), so `authorized_keys` is copied there, limited to Administrators and SYSTEM, as the server requires. It's a copy, so after your keys change it needs copying again. Without admin rights that file can't even be read, so `update_ssh` keeps a record of the last copy it made (`~/.local/share/dotfiles/administrators_authorized_keys`): when your keys match it, and the server's copy is still there, the same size, it's up to date.
- **Windows, the shell:** an SSH login gets Bash, Git's `bin\bash.exe` (the launcher, which sets `PATH` up as the Git Bash window does), instead of `cmd`. That's the server's `DefaultShell` in the registry (`HKLM\SOFTWARE\OpenSSH`), for every account that logs in over SSH. `scp` into the machine goes through it too, running Git's own `scp`; `sftp` doesn't.

Who does it:

- **Linux and macOS:** plain `update_ssh` sets up whatever SSH server is here, on or off, with `sudo`, only for what isn't in place yet; `--server` does too, when it turns one on. On macOS the server is always installed, so it's set up before you turn on Remote Login. After installing a server some other way, run `update_ssh` again.
- **Windows:** only `--server`, since all of it takes admin rights, and plain `update_ssh` never asks for them, so installing the dotfiles takes no UAC prompt. Instead it says when the server is out of date (after your keys change, say) and to run `update_ssh --server`, which brings it up to date. Each `--server` run that changes something takes one UAC prompt, with Windows' `sudo` or in a terminal opened as administrator, whether it updates, installs, or turns the server on or off; turning one on or off also brings its setup up to date in that same prompt.

Without admin rights, it says what still needs doing and to run it again.

## update_vim

[`update_vim`](../.local/scripts/update_vim) makes your Vim plugins match the list in [`~/.vimrc_plugins`](../.vimrc_plugins), without opening Vim:

```bash
update_vim   # install, update and remove plugins to match the list
```

It installs what's missing, updates the rest to their latest versions, and removes any that are no longer in the list. It also installs or updates [vim-plug](https://github.com/junegunn/vim-plug), which does the work; Vim gets that by itself too if it's missing. Without any plugins, Vim still works as usual.

## update_terminal

Windows Terminal's settings live in [`~/.config/windows-terminal/settings.json`](../.config/windows-terminal/settings.json), next to the images they use: the Bash profile's background image (`japan.jpg`) and icon (`bash.png`) (see [CREDITS.md](../.config/windows-terminal/CREDITS.md) for their sources and licences). The settings refer to the images as `%USERPROFILE%\.config\windows-terminal\...`, which works on any machine. Its font, JetBrains Mono NL, is kept with its licence in [`~/.config/fonts`](../.config/fonts) (see its [CREDITS.md](../.config/fonts/CREDITS.md)), since gVim uses it too; the settings name it, `JetBrains Mono NL`, rather than giving a path. To make Windows Terminal use all of this, run [`update_terminal`](../.local/scripts/update_terminal):

```bash
update_terminal          # link each install's settings folder to the dotfiles one
update_terminal --path   # or -p: show each installed Windows Terminal's settings folder
```

It covers each installed Windows Terminal (the normal and Preview versions, and Scoop's portable installs); versions that aren't installed are skipped. Each one's settings folder becomes a directory junction to `~/.config/windows-terminal`, which needs no administrator rights or Developer Mode. Windows Terminal then reads and saves the dotfiles `settings.json`, so changes made in its Settings show up as changes to commit. And since it watches that folder, it picks up a change at once, whether from its Settings, a `dgit pull` or an edit. Its own files (`state.json`: remembered windows and the like) sit there too, untracked.

Close every Windows Terminal window and open it again after linking; opening another window isn't enough, because it joins the one already running. No program may have its settings folder open while it's linked (an editor, an Explorer window, Windows Terminal). The folder it replaces is kept as `<name>.bak-<timestamp>`. Run it again if a reinstall resets Windows Terminal's settings folder.

It also installs the fonts in `~/.config/fonts` (`*.ttf`, `*.otf`) for your user only, which needs no administrator rights, so gVim can use them too. On Windows each is copied into your own fonts folder and registered under `HKCU`, the way Windows does when you choose "Install". On Linux they go in `~/.local/share/fonts` and fontconfig's cache is refreshed; on macOS they go in `~/Library/Fonts`. There, with no Windows Terminal, installing the fonts is all `update_terminal` does. Fonts already installed are left alone. To use another font, put its file in the folder, run `update_terminal`, and set it in the settings.

## deps

[`deps`](../.local/scripts/deps) reports which programs these dotfiles use, what each is for, and which are missing (and whether your SSH key is set up), with the command to install those on this system (Scoop, `apt`, `dnf`, `pacman`, `apk` or, on macOS, [pixi](https://pixi.sh)) or where to get them. It never installs anything itself.

```bash
deps   # show the report
```

It fails only if something required is missing; without an optional program, you just lose what it's for. The list is kept in the script, so add a program there when the dotfiles start using one.

## snip

[`snip`](../.local/scripts/snip) keeps files you start projects with, in `~/.config/snip`: each folder there is a snippet, and its files are what it creates. Anything with a `/` is a path instead, naming one file or folder in there: `makefile/Makefile`, or `./LICENSE` for a file at the top of `~/.config/snip`. Files at the top aren't snippets, so `snip` doesn't list them, but `snip .` does.

A snippet's name works in any case, and so does Tab: `snip TEST` gives you `test`. It's shown the way you made it, and two snippets can't differ only by case. Files inside a snippet follow the system's own rules.

```bash
snip                                  # list your snippets (-l, --list)
snip .                                # list everything at the top of ~/.config/snip, files too
snip -l makefile/src                  # list what's in a snippet, or a folder in it, like ls
snip makefile                         # copy the makefile snippet's files here
snip makefile/Makefile                # copy just that file (or folder) here; ./LICENSE for one at the top
snip makefile --add Makefile build.sh # add files (or folders) to it, making it if new (-a)
snip makefile/src --add main.c        # add them to that folder instead; . for the top
snip makefile --delete                # delete it (-d)
snip makefile/build.sh --delete       # delete just that file or folder
snip . --delete                       # delete everything in ~/.config/snip, after asking
snip --track                          # stage ~/.config/snip in dgit, to commit (-t)
```

Nothing is overwritten unless you add `-f` (`--force`), as in `snip makefile -f` or `snip -f makefile --add Makefile`. Copying skips each file that's already in the current directory and copies the rest, then lists what it `Skipped:` and `Created:`. `--add` won't replace a file or folder that's already there. With `-f`, both replace what's there.

The snippets are part of the dotfiles, but `--add` and `--delete` only change the files; run `snip --track` when you want to commit them. It stages every file in `~/.config/snip` in `dgit`, including any a snippet's own `.gitignore` would ignore (since that's part of the snippet), with executable files as executable, and the removal of any snippets you've deleted.

## send

[`send`](../.local/scripts/send) sends files to one of your devices with Tailscale's Taildrop (`tailscale file cp`).

```bash
send                              # show how to use it, and your devices
send iphone notes.txt photo.jpg   # send these files to the device named iphone in your tailnet
```

The device is its name in your tailnet, or its Tailscale IP. Before sending, `send` checks that each file exists, that the device is one Taildrop can send to (and lists yours if it isn't), and that it's online, since Taildrop only sends to online devices. Without Tailscale's `tailscale` command, it says to install Tailscale. In WSL it uses the Tailscale you have in Windows, so WSL doesn't need its own. On other Linux systems, Tailscale may need `sudo tailscale set --operator=$USER` once before you can send without `sudo`.

## hum

[`hum`](../.local/scripts/hum) keeps speakers or headphones that turn themselves off when nothing plays awake, by always playing a tone too low and quiet to hear (20 Hz, at 1% of full volume).

```bash
hum       # say whether it's on
hum on    # turn it on
hum off   # turn it off
```

It stays on, or off, through reboots: turned on, it starts when you log in, from the Startup folder on Windows, a LaunchAgent on macOS and a systemd user service on Linux (with `pw-play`, `paplay` or `aplay`). In WSL, run it in Windows instead.

A single sound looped forever goes quiet for good once its device disconnects or the computer sleeps. So it starts a new player every 5 seconds, on whatever device is in use then, just before the last one ends, and stops any that got stuck. That's often enough for headphones that stop listening after 10 seconds of silence and miss the start of the next sound. On Windows it plays through Git Bash's own sound device, `/dev/dsp`, as starting PowerShell that often takes several times the CPU.

While it's on, Windows and macOS don't go to sleep by themselves, as with any sound playing, so turn it off on a laptop running on battery. Linux usually still does. If your headphones still turn off, raise `HERTZ` or `LOUDNESS` at the top of the script, then turn it off and on.

## proj

[`proj`](../.local/bash/proj.bash) goes to one of your projects in `~/projects` or `~/Projects` (`projects` if you have both) from a few words of its path. In WSL it looks in your Windows projects too, and if both have one with the same name, you get the Linux one.

```bash
proj                # show how to use it
proj web photo      # go to ~/Projects/Web/Photo-Gallery
proj -o photo       # open that folder in Explorer, Finder or the file manager
proj -o photo index # open its index.html in the browser
proj -o . index     # open the index.html where you are
proj photo -- git pull # run a command in that folder
```

The words can be any part of the project's name or the folders it's in, in any order, and capitals and punctuation don't matter. Capitals you type do settle a tie, though: `Main` prefers `Main.java` to `main.py`, while `main` treats them the same. The project's name counts for more than its folders, and a whole name for more than part of one. Initials work too, like `pg` for `Photo-Gallery`. If several projects fit equally well, it lists them to pick from with one key press; `q`, Enter or Ctrl+C aborts.

If nothing matches, it looks for the closest project instead, allowing for typos (`galery`, `pohto`), skipped letters (`glry`) and words run together (`webphoto`), and says which one it took you to mean. The longer a word is, the more slips it allows.

A project is a folder with files or a `.git` in it; folders that hold only other folders just group them. `proj` is a shell function, not a script, since a script can't change your shell's folder.

With `-o` or `--open`, anywhere after `proj`, it opens the project's folder instead, or a file in it if some of the words fit one, and your shell stays where it is. Each file opens as [`open`](#open) would open it, so opening a script may run it. It leaves out files Git ignores and repos inside the project. With a dot before the words, it only looks where you are, in the same places as `:Find` below, and never goes on to other projects.

With `--` and a command, it runs that command in the project's folder, and your shell stays where it is. If the words fit a file, the command runs in the file's folder with the file added at the end, so `proj photo index -- vim` edits it. Your aliases and functions work too. If only a misspelling matches, it names the closest project but doesn't run anything.

When its output goes to another command, `proj` prints the full path of what `-o` would open instead, and your shell stays where it is:

```bash
proj photo index | open      # the same as proj -o photo index
cp "$(proj photo index)" .   # or use the path in any command
```

In Vim, `:proj` does the same for Vim's folder, from the same matching. It's in [`.vimrc_plugins`](../.vimrc_plugins), as the command `:Proj`, or `:z` for short. It can open a file too: when only some of the words fit a project's name, it looks for the rest among the project's files, so `:proj photo index` goes to `Photo-Gallery` and opens its `index.html`. It leaves out files Git ignores, repos inside the project, and images and other files that aren't text.

`:Find`, or `<Leader>f`, uses the same matching to open a file from where you are, without changing Vim's folder: `:Find index`. It searches the whole repo you're in, your dotfiles if you're in `~`, or anywhere else the current folder and below. More words narrow it down by folder: `:Find api index`. `:Proj . index` does the same.

If nothing there fits several words, `:Find` looks in your other projects as `:Proj` does, so `:Find photo index` also goes to `Photo-Gallery` and opens its `index.html`. It only goes to a project to open a file in it, never for a project's name alone or a typo. With a slash instead of a space, as in `:Find api/index`, it only looks where you are.

## open

[`open`](../.local/bash/open.bash) opens files, folders and links in their apps, the same way on Windows, macOS and Linux. In WSL, your Windows apps open them.

```bash
open                        # this folder, in Explorer, Finder or the file manager
open notes.pdf photo.png    # each in its app
open https://example.com    # in the browser
open build.py               # runs here, in the terminal
proj photo index | open     # what another command prints, one path or link per line
open --help                 # show how to use it
```

Scripts and console programs run in your terminal, from their own folder, so what they print stays: any file starting with `#!`, and Python, Bash, JavaScript, TypeScript, Ruby, Perl, PHP, Lua, R, Julia, Dart, Java, Go and PowerShell files by their endings. Each needs its language installed. So do programs: `.bat`, `.cmd` and each `.exe` that isn't a windowed one on Windows, and executables on Linux and macOS.

A type you've set a windowed app for yourself, such as an editor, opens in that instead: Open with > Always on Windows, Get Info > Open with > Change All on macOS, and your file manager's default app on Linux.

- **Windows:** it takes `C:\...` paths (quoted) as well as `/c/...`, and links like `shell:Downloads` or `ms-settings:`.
- **macOS:** with any option, it's the built-in `open`: `open -a Safari page.html`.
- **Linux:** it opens apps with `xdg-open`, from the `xdg-utils` package.

## Git keys and functions

[`git_functions.bash`](../.local/bash/git_functions.bash) adds Git shortcuts, each run by a key (set in [`.inputrc`](../.inputrc)) or by name. The key clears the command line and runs it.

| Key | Function | What it does |
|---|---|---|
| Ctrl+O | `git_status` | short status, with the branch and untracked files |
| Ctrl+T | `git_tracked` | stage every change to tracked files; press again to unstage everything |
| Ctrl+] | `git_commit` | commit what's staged, or everything if nothing is |
| Ctrl+G | `git_diff` | what `git_commit` would commit: what's staged, or, if nothing is, all your changes since the last commit, new files included; while resolving conflicts, just the conflicted files |
| Ctrl+H | `git_log` | the last 11 commits, or as many as fit on screen; a merge shows as one commit, without the commits it brought in |
| Ctrl+/ | `git_branches` | all branches, local and remote, with their upstreams |
| Ctrl+R | `git_fetch` | fetch, following a change to a remote's default branch |
| Ctrl+P | `git_sync` | push if you have unpushed commits, otherwise pull; asks what to do after an amend (below) |

- **`git_sync`** asks first when your branch and the one it follows, such as `origin/main`, have split. If you amended or rebased pushed commits here, it offers to force push them. If that was done on another machine, it offers to reset your branch to the remote's version, which keeps uncommitted changes, or stops if they're in the way. It lists the commits on each side first. If both sides have new commits, it only says so and changes nothing. The force push uses `--force-with-lease --force-if-includes` (Git 2.30 or newer), so it can't replace commits you've never had.
- **`git_commit [message]`** commits with that message instead of opening the editor. Before committing, it lists files that look like secrets (`.env`, keys, credentials) or junk (`node_modules/`, `.DS_Store`, caches) and offers to leave them out.
- **`git_log [count]`** shows that many commits instead. To see the commits merges brought in, use `git log --graph`.
- **`git`** itself is a function: in your home folder it runs `dgit`, except for `git clone`, `git config` and Git's own help.

`.gitconfig` adds three aliases:

```bash
git alias    # list your aliases
git amend    # commit --amend
git mode     # the mode of each new file, and mode changes, in what's staged
```

## Other shell additions

[`dotfiles_completions.bash`](../.local/bash/dotfiles_completions.bash) sets up Tab: `snip`'s snippets, and the bash-completion package and Apple's Git completion if they're installed. It has a place for ones that only some systems should load.

[`os_specific.bash`](../.local/bash/os_specific.bash) adds, for each system:

- **`ls`** with colors.
- **`wsl`** on Windows starts in your Linux home, or in the Windows folder you give it first, as in `wsl .` or `wsl ../folder`. A folder needs a slash in it (`wsl folder/`), or it's taken as a command. Paths in commands work too, both Linux ones and Git Bash's: `wsl ls /etc /c/Users`.
- On Windows, a Bash started by Windows' own Vim in a `C:/...` folder switches to the `/c/...` form, so the prompt shows `~`.
