# ~/.bash_profile — AgyOS

# Garante scripts do usuario e binarios locais (agy) no PATH em sessoes de login e labwc.
if [ -d "$HOME/.local/bin" ]; then
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) export PATH="$HOME/.local/bin:$PATH" ;;
    esac
fi

[ -f "$HOME/.bashrc" ] && . "$HOME/.bashrc"
