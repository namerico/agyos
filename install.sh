#!/usr/bin/env bash
# install.sh — Instalador reproduzivel do AgyOS (rodar a partir da ISO live do Arch Linux em UEFI).
# ATENCAO:
#   - Em nova instalacao, apaga APENAS o SSD confirmado duas vezes (trava dupla).
#   - Em modo retomada (--resume), NAO reparticiona nem apaga nada que ja foi instalado.
#   - O HD secundario (/mnt/arquivo) NUNCA e formatado.
set -euo pipefail

KIT_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT_DIR="/root/agyos-kit"
STATE_FILE="/mnt/var/lib/agyos-install.state"
AGYOS_USER="namericonunes"
AGYOS_HOST="agyos"
TIMEZONE="America/Sao_Paulo"
KEYMAP="br-abnt2"
UID_USER="1000"
GID_USER="1000"

MODE="ask"
if [ "${1:-}" = "--resume" ]; then
    MODE="resume"
elif [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
    cat <<EOF
Uso: bash install.sh [--resume]

Opcoes:
  (sem opcao)  Pergunta se e nova instalacao ou retomada (detecta instalacao parcial em /mnt)
  --resume     Retoma uma instalacao existente sem reparticionar nem formatar o SSD
EOF
    exit 0
fi

SSD_DISK=""
EFI_PART=""
ROOT_PART=""
ROOT_PARTUUID=""
DATA_FSTAB_LINE=""

die() {
    echo "ERRO: $*" >&2
    exit 1
}

info() {
    echo ""
    echo "==> $*"
}

mark_done() {
    mkdir -p "$(dirname "$STATE_FILE")"
    touch "$STATE_FILE"
    if ! grep -qxF "$1" "$STATE_FILE"; then
        printf '%s\n' "$1" >> "$STATE_FILE"
    fi
}

is_done() {
    [ -f "$STATE_FILE" ] && grep -qxF "$1" "$STATE_FILE"
}

check_prereqs() {
    [ "$(id -u)" -eq 0 ] || die "Execute como root a partir da ISO live do Arch Linux."
    [ -d /sys/firmware/efi/efivars ] || die "Boot nao esta em modo UEFI. Reinicie o pendrive em modo UEFI."

    local req
    for req in \
        "$KIT_SRC/packages/pacotes-base.txt" \
        "$KIT_SRC/configs/boot/loader.conf" \
        "$KIT_SRC/configs/boot/agyos.conf.template" \
        "$KIT_SRC/configs/etc/sudoers.d/agyos" \
        "$KIT_SRC/configs/etc/greetd/config.toml" \
        "$KIT_SRC/configs/etc/snapper/configs/root" \
        "$KIT_SRC/configs/etc/udev/rules.d/80-ydotool.rules" \
        "$KIT_SRC/configs/etc/pipewire/10-mic-phase-fix.conf.template" \
        "$KIT_SRC/configs/home/config/systemd/user/ydotoold.service" \
        "$KIT_SRC/scripts/agyos-session" \
        "$KIT_SRC/scripts/agyos-browser" \
        "$KIT_SRC/scripts/agyos-mic-fix" \
        "$KIT_SRC/scripts/agyos-tools-setup" \
        "$KIT_SRC/scripts/agyos-mcp-bridge" \
        "$KIT_SRC/scripts/agyos-tailscale-setup" \
        "$KIT_SRC/agente/AGENTS.md"; do
        [ -e "$req" ] || die "Arquivo obrigatorio ausente no kit: $req"
    done

    local tool
    for tool in lsblk blkid sfdisk mkfs.fat mkfs.btrfs pacstrap genfstab arch-chroot; do
        command -v "$tool" >/dev/null 2>&1 || die "Ferramenta ausente no ambiente live: $tool"
    done

    info "Verificando conexao com a internet..."
    if ! curl -fsI --max-time 8 https://archlinux.org >/dev/null 2>&1; then
        die "Sem internet. Conecte o Wi-Fi antes com: iwctl"
    fi

    timedatectl set-ntp true || true
    loadkeys "$KEYMAP" || true
}

stage_kit() {
    info "Copiando kit para area segura fora de /mnt ($KIT_DIR)..."
    if [ "$KIT_SRC" = "$KIT_DIR" ]; then
        return 0
    fi
    rm -rf "$KIT_DIR" || die "Nao foi possivel limpar $KIT_DIR antes de copiar o kit."
    mkdir -p "$KIT_DIR" || die "Nao foi possivel criar $KIT_DIR."
    cp -a "$KIT_SRC/." "$KIT_DIR/" || die "Falha ao copiar o kit de $KIT_SRC para $KIT_DIR. Nenhum disco foi alterado."
    [ -f "$KIT_DIR/packages/pacotes-base.txt" ] || die "Copia do kit incompleta em $KIT_DIR. Nenhum disco foi alterado."
    cd "$KIT_DIR" || die "Nao foi possivel entrar em $KIT_DIR."
}

choose_mode() {
    if [ "$MODE" = "resume" ]; then
        info "Modo retomada ativado (--resume). Nenhum disco sera reparticionado ou formatado."
        return 0
    fi

    if [ -f "$STATE_FILE" ] || [ -x /mnt/usr/bin/pacman ]; then
        echo ""
        echo "Detectada instalacao existente em /mnt."
        printf "Deseja RETOMAR sem apagar o que ja foi instalado? [S/n] "
        read -r ans
        case "$ans" in
            n|N|nao|NAO)
                MODE="fresh"
                ;;
            *)
                MODE="resume"
                return 0
                ;;
        esac
    fi

    echo ""
    echo "Escolha o modo de instalacao:"
    echo "  [1] Nova instalacao (apaga o SSD que voce confirmar duas vezes)"
    echo "  [2] Retomar instalacao existente (NAO apaga nem reparticiona)"
    printf "Opcao [1/2]: "
    read -r opt
    case "$opt" in
        2) MODE="resume" ;;
        1) MODE="fresh" ;;
        *) die "Opcao invalida: $opt. Nada foi alterado." ;;
    esac
}

select_disks_fresh() {
    info "Discos e particoes detectados:"
    lsblk -o NAME,PATH,SIZE,TYPE,TRAN,MODEL,FSTYPE,LABEL,MOUNTPOINTS
    echo ""

    printf "Digite o caminho do SSD de 128 GB a APAGAR (ex.: /dev/sda ou /dev/nvme0n1): "
    read -r SSD_DISK
    [ -b "$SSD_DISK" ] || die "Dispositivo invalido: $SSD_DISK"

    local disk_type
    disk_type="$(lsblk -dn -o TYPE "$SSD_DISK" 2>/dev/null || true)"
    [ "$disk_type" = "disk" ] || die "$SSD_DISK nao e um disco inteiro (tipo detectado: ${disk_type:-desconhecido})."

    local ssd_model ssd_size
    ssd_model="$(lsblk -dn -o MODEL "$SSD_DISK" 2>/dev/null | xargs || echo "desconhecido")"
    ssd_size="$(lsblk -dn -o SIZE "$SSD_DISK" 2>/dev/null | xargs || echo "desconhecido")"

    echo ""
    echo "DISCO ALVO SELECIONADO: $SSD_DISK ($ssd_size — $ssd_model)"
    echo "Particoes atuais que serao APAGADAS:"
    lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS "$SSD_DISK"
    echo ""

    printf "TRAVA 1/2 — Redigite exatamente o caminho do SSD (%s): " "$SSD_DISK"
    read -r confirm_path
    [ "$confirm_path" = "$SSD_DISK" ] || die "Confirmacao divergente. Nada foi alterado."

    printf "TRAVA 2/2 — Digite exatamente 'APAGAR TODO O SSD' para continuar: "
    read -r confirm_phrase
    [ "$confirm_phrase" = "APAGAR TODO O SSD" ] || die "Frase de confirmacao incorreta. Nada foi alterado."

    # HD secundario opcional (/mnt/arquivo) — NUNCA formatado.
    echo ""
    printf "Particao do HD de 500 GB para /mnt/arquivo (ex.: /dev/sdb1, ou Enter para pular): "
    read -r DATA_PART
    DATA_FSTAB_LINE=""
    if [ -n "$DATA_PART" ]; then
        [ -b "$DATA_PART" ] || die "Particao invalida para /mnt/arquivo: $DATA_PART"
        local data_parent
        data_parent="/dev/$(lsblk -dn -o PKNAME "$DATA_PART" 2>/dev/null || true)"
        if [ "$DATA_PART" = "$SSD_DISK" ] || [ "$data_parent" = "$SSD_DISK" ]; then
            die "Recusado: $DATA_PART pertence ao SSD selecionado ($SSD_DISK)."
        fi

        local data_uuid data_fs opts
        data_uuid="$(blkid -s UUID -o value "$DATA_PART" || true)"
        data_fs="$(blkid -s TYPE -o value "$DATA_PART" || true)"
        [ -n "$data_uuid" ] && [ -n "$data_fs" ] || die "Nao foi possivel detectar UUID/filesystem de $DATA_PART."

        case "$data_fs" in
            ntfs)
                data_fs="ntfs3"
                opts="defaults,nofail,x-systemd.device-timeout=5,uid=${UID_USER},gid=${GID_USER},umask=022"
                ;;
            exfat|vfat)
                opts="defaults,nofail,x-systemd.device-timeout=5,uid=${UID_USER},gid=${GID_USER},umask=022"
                ;;
            btrfs)
                opts="defaults,nofail,noatime,x-systemd.device-timeout=5"
                ;;
            *)
                opts="defaults,nofail,noatime,x-systemd.device-timeout=5"
                ;;
        esac

        DATA_FSTAB_LINE="UUID=${data_uuid}  /mnt/arquivo  ${data_fs}  ${opts}  0 0"
        echo ""
        echo "Entrada que sera adicionada ao /etc/fstab (o HD NAO sera formatado):"
        echo "  $DATA_FSTAB_LINE"
        printf "Confirmar esta entrada? [s/N] "
        read -r ok_data
        case "$ok_data" in
            s|S|sim|SIM) ;;
            *) die "Cancelado antes de alterar qualquer disco." ;;
        esac
    fi
}

resume_mount() {
    info "Preparando retomada sem formatar nenhum disco..."
    if mountpoint -q /mnt && [ "$(findmnt -no FSTYPE /mnt 2>/dev/null || true)" = "btrfs" ]; then
        ROOT_PART="$(findmnt -no SOURCE /mnt | sed 's/\[.*\]$//')"
        EFI_PART="$(findmnt -no SOURCE /mnt/boot 2>/dev/null || true)"
        echo "Reaproveitando /mnt ja montado ($ROOT_PART)."
    else
        lsblk -o NAME,PATH,SIZE,TYPE,TRAN,MODEL,FSTYPE,LABEL,MOUNTPOINTS
        echo ""
        printf "Informe a particao raiz Btrfs ja criada (ex.: /dev/sda2): "
        read -r ROOT_PART
        [ -b "$ROOT_PART" ] || die "Particao invalida: $ROOT_PART"
        [ "$(blkid -s TYPE -o value "$ROOT_PART" || true)" = "btrfs" ] || die "$ROOT_PART nao e Btrfs. Nada foi alterado."

        printf "Informe a particao EFI FAT32 ja criada (ex.: /dev/sda1): "
        read -r EFI_PART
        [ -b "$EFI_PART" ] || die "Particao EFI invalida: $EFI_PART"
        [ "$(blkid -s TYPE -o value "$EFI_PART" || true)" = "vfat" ] || die "$EFI_PART nao e FAT32. Nada foi alterado."

        local btrfs_opts="noatime,compress=zstd:3,space_cache=v2"
        umount -R /mnt 2>/dev/null || true
        mount -o "${btrfs_opts},subvol=@" "$ROOT_PART" /mnt \
            || die "Nao foi possivel montar subvolume @ de $ROOT_PART."
        mkdir -p /mnt/home /mnt/.snapshots /mnt/boot /mnt/mnt/arquivo
        mount -o "${btrfs_opts},subvol=@home" "$ROOT_PART" /mnt/home \
            || die "Nao foi possivel montar subvolume @home de $ROOT_PART."
        mount -o "${btrfs_opts},subvol=@snapshots" "$ROOT_PART" /mnt/.snapshots \
            || die "Nao foi possivel montar subvolume @snapshots de $ROOT_PART."
        mount "$EFI_PART" /mnt/boot \
            || die "Nao foi possivel montar $EFI_PART em /mnt/boot."
    fi

    ROOT_PARTUUID="$(blkid -s PARTUUID -o value "$ROOT_PART")"
    [ -n "$ROOT_PARTUUID" ] || die "Nao foi possivel ler PARTUUID de $ROOT_PART."
    mark_done "partitioned"
}

partition_and_mount() {
    info "Particionando $SSD_DISK (GPT: 512M EFI + resto Btrfs)..."
    umount -R /mnt 2>/dev/null || true

    sfdisk --wipe always "$SSD_DISK" <<'EOF'
label: gpt
size=512M, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="EFI"
type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="AGYOS"
EOF
    partprobe "$SSD_DISK" 2>/dev/null || true
    udevadm settle 2>/dev/null || sleep 2

    local part_prefix=""
    [[ "$SSD_DISK" =~ [0-9]$ ]] && part_prefix="p"
    EFI_PART="${SSD_DISK}${part_prefix}1"
    ROOT_PART="${SSD_DISK}${part_prefix}2"

    [ -b "$EFI_PART" ] && [ -b "$ROOT_PART" ] || die "Particoes nao apareceram: $EFI_PART / $ROOT_PART"

    info "Formatando EFI (FAT32) e raiz (Btrfs)..."
    mkfs.fat -F32 -n AGYOS_EFI "$EFI_PART"
    mkfs.btrfs -f -L AGYOS "$ROOT_PART"

    info "Criando subvolumes @, @home e @snapshots..."
    mount "$ROOT_PART" /mnt
    btrfs subvolume create /mnt/@
    btrfs subvolume create /mnt/@home
    btrfs subvolume create /mnt/@snapshots
    umount /mnt

    local btrfs_opts="noatime,compress=zstd:3,space_cache=v2"
    mount -o "${btrfs_opts},subvol=@" "$ROOT_PART" /mnt
    mkdir -p /mnt/home /mnt/.snapshots /mnt/boot /mnt/mnt/arquivo
    mount -o "${btrfs_opts},subvol=@home" "$ROOT_PART" /mnt/home
    mount -o "${btrfs_opts},subvol=@snapshots" "$ROOT_PART" /mnt/.snapshots
    mount "$EFI_PART" /mnt/boot

    ROOT_PARTUUID="$(blkid -s PARTUUID -o value "$ROOT_PART")"
    [ -n "$ROOT_PARTUUID" ] || die "Nao foi possivel ler PARTUUID de $ROOT_PART."
    mark_done "partitioned"
}

install_packages() {
    if is_done "packages_installed" || { [ "$MODE" = "resume" ] && [ -x /mnt/usr/bin/pacman ] && [ -x /mnt/usr/bin/greetd ] && [ -x /mnt/usr/bin/ydotool ] && [ -x /mnt/usr/bin/tailscale ]; }; then
        info "Pacotes ja instalados em /mnt — pulando pacstrap."
        mark_done "packages_installed"
        return 0
    fi
    info "Instalando pacotes da v1 (packages/pacotes-base.txt)..."
    mapfile -t pkgs < <(grep -vE '^\s*(#|$)' "$KIT_DIR/packages/pacotes-base.txt")
    [ "${#pkgs[@]}" -gt 0 ] || die "Lista de pacotes vazia."
    pacstrap -K /mnt "${pkgs[@]}"
    mark_done "packages_installed"
}

configure_fstab() {
    if is_done "fstab_done" || { [ "$MODE" = "resume" ] && [ -s /mnt/etc/fstab ] && grep -qE 'subvol=/?@([,[:space:]]|$)' /mnt/etc/fstab; }; then
        info "/etc/fstab ja preenchido — mantendo como esta."
        mark_done "fstab_done"
        return 0
    fi
    info "Gerando /etc/fstab..."
    genfstab -U /mnt >> /mnt/etc/fstab
    if [ -n "$DATA_FSTAB_LINE" ]; then
        printf '\n# HD secundario de 500 GB (preservado, nunca formatado pelo instalador)\n%s\n' \
            "$DATA_FSTAB_LINE" >> /mnt/etc/fstab
    fi
    mark_done "fstab_done"
}

copy_configs_and_kit() {
    info "Copiando configuracoes de sistema e boot..."
    install -d /mnt/etc/greetd /mnt/etc/systemd/journald.conf.d /mnt/etc/sudoers.d \
               /mnt/etc/snapper/configs /mnt/etc/conf.d /mnt/etc/NetworkManager/conf.d \
               /mnt/etc/udev/rules.d /mnt/etc/pipewire /mnt/boot/loader/entries

    install -m 0644 "$KIT_DIR/configs/etc/greetd/config.toml" /mnt/etc/greetd/config.toml
    install -m 0644 "$KIT_DIR/configs/etc/systemd/zram-generator.conf" /mnt/etc/systemd/zram-generator.conf
    install -m 0644 "$KIT_DIR/configs/etc/systemd/journald.conf.d/agyos.conf" /mnt/etc/systemd/journald.conf.d/agyos.conf
    install -m 0440 "$KIT_DIR/configs/etc/sudoers.d/agyos" /mnt/etc/sudoers.d/agyos
    install -m 0640 "$KIT_DIR/configs/etc/snapper/configs/root" /mnt/etc/snapper/configs/root
    install -m 0644 "$KIT_DIR/configs/etc/locale.conf" /mnt/etc/locale.conf
    install -m 0644 "$KIT_DIR/configs/etc/vconsole.conf" /mnt/etc/vconsole.conf
    install -m 0644 "$KIT_DIR/configs/etc/NetworkManager/conf.d/agyos.conf" /mnt/etc/NetworkManager/conf.d/agyos.conf
    install -m 0644 "$KIT_DIR/configs/etc/udev/rules.d/80-ydotool.rules" /mnt/etc/udev/rules.d/80-ydotool.rules
    install -m 0644 "$KIT_DIR/configs/etc/pipewire/10-mic-phase-fix.conf.template" /mnt/etc/pipewire/10-mic-phase-fix.conf.template
    printf 'SNAPPER_CONFIGS="root"\n' > /mnt/etc/conf.d/snapper

    install -m 0644 "$KIT_DIR/configs/boot/loader.conf" /mnt/boot/loader/loader.conf
    sed "s/__ROOT_PARTUUID__/${ROOT_PARTUUID}/g" \
        "$KIT_DIR/configs/boot/agyos.conf.template" \
        > /mnt/boot/loader/entries/agyos.conf

    # Copia o kit para /tmp/agyos-kit dentro do chroot para popular o home depois que o usuario existir.
    rm -rf /mnt/tmp/agyos-kit
    cp -a "$KIT_DIR" /mnt/tmp/agyos-kit
    mark_done "configs_copied"
}

configure_chroot() {
    info "Configurando sistema dentro do arch-chroot (script em arquivo para preservar o teclado interativo)..."

    cat > /mnt/tmp/agyos-chroot.sh <<'CHROOT'
#!/usr/bin/env bash
set -euo pipefail

AGYOS_USER="$1"
AGYOS_HOST="$2"
TIMEZONE="$3"
UID_USER="$4"
GID_USER="$5"

set_password() {
    local target="$1"
    local label="$2"
    local status=""

    if [ ! -r /dev/tty ]; then
        echo "ERRO: nenhum terminal interativo (/dev/tty) disponivel para definir a senha de ${label}." >&2
        exit 1
    fi

    status="$(passwd -S "$target" 2>/dev/null | awk '{print $2}' || true)"
    if [ "$status" = "P" ]; then
        printf "\nA senha de %s ja esta definida. Manter a atual? [S/n] " "$label"
        read -r keep < /dev/tty
        case "$keep" in
            n|N|nao|NAO) ;;
            *) echo "Mantendo senha atual de ${label}."; return 0 ;;
        esac
    fi

    while true; do
        echo ""
        echo "Defina a senha de ${label} (nada aparece enquanto digita):"
        if passwd "$target" < /dev/tty; then
            echo "OK: senha de ${label} definida."
            break
        fi
        echo "As senhas nao coincidiram ou houve falha. Vamos tentar de novo."
    done
}

ln -sf "/usr/share/zoneinfo/${TIMEZONE}" /etc/localtime
hwclock --systohc

sed -i 's/^#pt_BR\.UTF-8 UTF-8/pt_BR.UTF-8 UTF-8/' /etc/locale.gen
locale-gen

printf '%s\n' "$AGYOS_HOST" > /etc/hostname
cat > /etc/hosts <<EOF
127.0.0.1   localhost
::1         localhost
127.0.1.1   ${AGYOS_HOST}.localdomain ${AGYOS_HOST}
EOF

if ! id "$AGYOS_USER" >/dev/null 2>&1; then
    groupadd -g "$GID_USER" "$AGYOS_USER" 2>/dev/null || true
    useradd -m -u "$UID_USER" -g "$GID_USER" \
        -G wheel,video,audio,input,lp \
        -s /bin/bash "$AGYOS_USER"
else
    usermod -aG wheel,video,audio,input,lp "$AGYOS_USER"
fi

set_password "root" "ROOT"
set_password "$AGYOS_USER" "usuario ${AGYOS_USER}"

# Permite que o usuario do grupo wheel use sudo COM senha para tudo que nao for pacman/snapper.
sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers
visudo -cf /etc/sudoers
visudo -cf /etc/sudoers.d/agyos

bootctl install

chmod 750 /.snapshots

# tailscaled sobe pronto para o login guiado no primeiro boot (nunca roda 'tailscale up' automatico).
systemctl enable greetd NetworkManager bluetooth systemd-timesyncd snapper-cleanup.timer tailscaled

# Estrutura de pastas minima (em portugues, sem acento) e configs do usuario.
UHOME="/home/${AGYOS_USER}"
KIT="/tmp/agyos-kit"

mkdir -p \
    "$UHOME/agente/logs" \
    "$UHOME/sistema" \
    "$UHOME/projetos" \
    "$UHOME/documentos" \
    "$UHOME/imagens/capturas" \
    "$UHOME/downloads" \
    "$UHOME/videos" \
    "$UHOME/.local/bin" \
    "$UHOME/.local/opt/browseros/versions" \
    "$UHOME/.local/opt/obscura" \
    "$UHOME/.local/opt/deskdive" \
    "$UHOME/.config/labwc" \
    "$UHOME/.config/foot" \
    "$UHOME/.config/fuzzel" \
    "$UHOME/.config/mako" \
    "$UHOME/.config/agyos" \
    "$UHOME/.config/systemd/user" \
    "$UHOME/.config/pipewire/pipewire.conf.d"

cp -a "$KIT/configs/home/config/labwc/." "$UHOME/.config/labwc/"
cp -a "$KIT/configs/home/config/foot/." "$UHOME/.config/foot/"
cp -a "$KIT/configs/home/config/fuzzel/." "$UHOME/.config/fuzzel/"
cp -a "$KIT/configs/home/config/mako/." "$UHOME/.config/mako/"
cp -a "$KIT/configs/home/config/systemd/user/ydotoold.service" "$UHOME/.config/systemd/user/ydotoold.service"
cp -a "$KIT/configs/home/bash/.bash_profile" "$UHOME/.bash_profile"
cp -a "$KIT/configs/home/bash/.bashrc" "$UHOME/.bashrc"
chmod +x "$UHOME/.config/labwc/autostart"

cp -a "$KIT/scripts/." "$UHOME/.local/bin/"
chmod +x "$UHOME/.local/bin/agyos-"*

cp -a "$KIT/agente/." "$UHOME/agente/"

# Espelha o kit e a lista de pacotes em ~/sistema/ e inicia/atualiza o Git.
cp -a "$KIT/packages" "$KIT/configs" "$KIT/scripts" "$KIT/docs" "$KIT/README.md" "$KIT/install.sh" "$UHOME/sistema/"
pacman -Qqe | sort > "$UHOME/sistema/pacotes-instalados.txt"

chown -R "${AGYOS_USER}:${AGYOS_USER}" "$UHOME"

su - "$AGYOS_USER" -c '
    cd ~/sistema
    if [ ! -d .git ]; then
        git init -b main
    fi
    git config user.name "namericonunes"
    git config user.email "namericonunes@agyos.local"
    git add .
    if ! git diff --cached --quiet; then
        git commit -m "AgyOS — instalacao inicial"
    fi
'

rm -rf "$KIT"

# Primeiro snapshot (via --no-dbus dentro do chroot; se falhar, orienta criar no primeiro boot).
if snapper --no-dbus -c root create -c number -d "instalacao-inicial-agyos"; then
    echo "OK: primeiro snapshot do Snapper criado."
else
    echo "Aviso: crie o primeiro snapshot apos o reboot com: sudo snapper -c root create -c number -d instalacao-inicial-agyos"
fi
CHROOT

    chmod 700 /mnt/tmp/agyos-chroot.sh
    arch-chroot /mnt /bin/bash /tmp/agyos-chroot.sh "$AGYOS_USER" "$AGYOS_HOST" "$TIMEZONE" "$UID_USER" "$GID_USER"
    rm -f /mnt/tmp/agyos-chroot.sh
    mark_done "chroot_done"
}

finish() {
    info "Instalacao base concluida!"
    cat <<EOF
Proximos passos (etapas guiadas no primeiro boot, como usuario comum):
  1. Desmonte e reinicie (retire o pendrive):
       umount -R /mnt && reboot
  2. Faca login no tuigreet com o usuario ${AGYOS_USER} e sua senha.
  3. Instale e conecte o agy:
       curl -fsSL https://antigravity.google/cli/install.sh | bash
       agy login
  4. Instale o BrowserOS neo e registre o MCP (porta 9010):
       agyos-browser-update
       agyos-browser --setup-mcp
  5. Se o microfone interno tiver canais em fase invertida:
       agyos-mic-fix --apply
  6. Opcionais guiados (Obscura headless + DeskDive olhos + ydotool + Tailscale Serve):
       agyos-tools-setup --all
       agyos-tailscale-setup --login
       agyos-tailscale-setup --enable
       systemctl --user enable --now ydotoold.service
  7. Registre a primeira medicao:
       agyos-medir --save --label "primeiro-boot-limpo"

Guia completo em ~/sistema/docs/roteiro-instalacao.md
EOF
}

main() {
    check_prereqs
    stage_kit
    choose_mode
    if [ "$MODE" = "resume" ]; then
        resume_mount
    else
        select_disks_fresh
        partition_and_mount
    fi
    install_packages
    configure_fstab
    copy_configs_and_kit
    configure_chroot
    finish
}

main "$@"
