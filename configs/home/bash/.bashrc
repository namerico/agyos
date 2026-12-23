# ~/.bashrc — AgyOS

# Nao faz nada em shell nao interativo.
[[ $- != *i* ]] && return

if [ -d "$HOME/.local/bin" ]; then
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) export PATH="$HOME/.local/bin:$PATH" ;;
    esac
fi

export EDITOR=nano
export VISUAL=nano
export PAGER=less

HISTCONTROL=ignoreboth:erasedups
HISTSIZE=5000
HISTFILESIZE=10000
shopt -s histappend

if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init bash)"
fi

if [ -f /usr/share/bash-completion/bash_completion ]; then
    . /usr/share/bash-completion/bash_completion
fi

PS1='[\u@\h \W]\$ '

alias ll='ls -lh --color=auto'
alias la='ls -lah --color=auto'
alias agy-ok='agyos-session'
alias medir='agyos-medir'
alias browser='agyos-browser'
alias rollback='agyos-rollback'
alias backup='agyos-backup'
