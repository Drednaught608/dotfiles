# Login shells read this instead of ~/.bashrc: macOS's Terminal opens one, as do
# Git Bash and ssh. So load ~/.bashrc, when there's someone to type at it.
case $- in *i*) . ~/.bashrc ;; esac
