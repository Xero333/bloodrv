# BusyBox ash expands the hostname and working directory at each prompt.
PS1='\u@\h:\w\$ '
export HISTFILE="$HOME/.ash_history"
alias ls='ls --color=auto'
alias ll='ls -lh'
alias la='ls -A'
