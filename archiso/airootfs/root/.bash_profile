# shellcheck shell=bash
# Perfil live do AgyOS (executado somente na ISO de instalacao, nunca no sistema instalado).
export LANG=C.UTF-8
if [ -t 0 ] && [ "$(tty 2>/dev/null || true)" = "/dev/tty1" ] && [ ! -e /run/agyos-installer-launched ]; then
    touch /run/agyos-installer-launched
    loadkeys br-abnt2 2>/dev/null || true
    clear
    cat /etc/motd
    echo ""
    printf "Iniciar o instalador guiado do AgyOS agora? [S/n] "
    read -r _ans || _ans="n"
    case "$_ans" in
        n|N|nao|NAO)
            echo "Shell livre. Quando quiser instalar: bash /opt/agyos-kit/install.sh"
            ;;
        *)
            bash /opt/agyos-kit/install.sh || echo ""
            echo "Instalador encerrado. Para retomar sem apagar nada: bash /opt/agyos-kit/install.sh --resume"
            ;;
    esac
fi
