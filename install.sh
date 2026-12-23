#!/usr/bin/env bash
# install.sh — Instalador reproduzivel do AgyOS (rodar a partir da ISO live do Arch Linux em UEFI).
# ATENCAO: este script apaga APENAS o SSD que voce confirmar explicitamente duas vezes.
#          O HD secundario (/mnt/arquivo) NUNCA e formatado.
set -euo pipefail

KIT_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT_DIR="/root/agyos-kit"
AGYOS_USER="namericonunes"
AGYOS_HOST="agyos"
TIMEZONE="America/Sao_Paulo"
KEYMAP="br-abnt2"
UID_USER="1000"
GID_USER="1000"

die() {
    echo "ERRO: $*" >&2
    exit 1
}

info() {
    echo ""
    echo "==> $*"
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
        "$KIT_SRC/scripts/agyos-session" \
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

select_disks() {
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
}

install_packages() {
    info "Instalando pacotes da v1 (packages/pacotes-base.txt)..."
    mapfile -t pkgs < <(grep -vE '^\s*(#|$)' "$KIT_DIR/packages/pacotes-base.txt")
    [ "${#pkgs[@]}" -gt 0 ] || die "Lista de pacotes vazia."
    pacstrap -K /mnt "${pkgs[@]}"
}

configure_fstab() {
    info "Gerando /etc/fstab..."
    genfstab -U /mnt >> /mnt/etc/fstab
    if [ -n "$DATA_FSTAB_LINE" ]; then
        printf '\n# HD secundario de 500 GB (preservado, nunca formatado pelo instalador)\n%s\n' \
            "$DATA_FSTAB_LINE" >> /mnt/etc/fstab
    fi
}

copy_configs_and_kit() {
    info "Copiando configuracoes de sistema e boot..."
    install -d /mnt/etc/greetd /mnt/etc/systemd/journald.conf.d /mnt/etc/sudoers.d \
               /mnt/etc/snapper/configs /mnt/etc/conf.d /mnt/etc/NetworkManager/conf.d \
               /mnt/boot/loader/entries

    install -m 0644 "$KIT_DIR/configs/etc/greetd/config.toml" /mnt/etc/greetd/config.toml
    install -m 0644 "$KIT_DIR/configs/etc/systemd/zram-generator.conf" /mnt/etc/systemd/zram-generator.conf
    install -m 0644 "$KIT_DIR/configs/etc/systemd/journald.conf.d/agyos.conf" /mnt/etc/systemd/journald.conf.d/agyos.conf
    install -m 0440 "$KIT_DIR/configs/etc/sudoers.d/agyos" /mnt/etc/sudoers.d/agyos
    install -m 0640 "$KIT_DIR/configs/etc/snapper/configs/root" /mnt/etc/snapper/configs/root
    install -m 0644 "$KIT_DIR/configs/etc/locale.conf" /mnt/etc/locale.conf
    install -m 0644 "$KIT_DIR/configs/etc/vconsole.conf" /mnt/etc/vconsole.conf
    install -m 0644 "$KIT_DIR/configs/etc/NetworkManager/conf.d/agyos.conf" /mnt/etc/NetworkManager/conf.d/agyos.conf
    printf 'SNAPPER_CONFIGS="root"\n' > /mnt/etc/conf.d/snapper

    install -m 0644 "$KIT_DIR/configs/boot/loader.conf" /mnt/boot/loader/loader.conf
    sed "s/__ROOT_PARTUUID__/${ROOT_PARTUUID}/g" \
        "$KIT_DIR/configs/boot/agyos.conf.template" \
        > /mnt/boot/loader/entries/agyos.conf

    # Copia o kit para /tmp/agyos-kit dentro do chroot para popular o home depois que o usuario existir.
    rm -rf /mnt/tmp/agyos-kit
    cp -a "$KIT_DIR" /mnt/tmp/agyos-kit
}

configure_chroot() {
    info "Configurando sistema dentro do arch-chroot..."
    arch-chroot /mnt /bin/bash -euo pipefail -s -- "$AGYOS_USER" "$AGYOS_HOST" "$TIMEZONE" "$UID_USER" "$GID_USER" <<'CHROOT'
AGYOS_USER="$1"
AGYOS_HOST="$2"
TIMEZONE="$3"
UID_USER="$4"
GID_USER="$5"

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
fi

echo ""
echo "Defina a senha do ROOT:"
passwd

echo ""
echo "Defina a senha do usuario ${AGYOS_USER}:"
passwd "$AGYOS_USER"

# Permite que o usuario do grupo wheel use sudo COM senha para tudo que nao for pacman/snapper.
sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers
visudo -cf /etc/sudoers
visudo -cf /etc/sudoers.d/agyos

bootctl install

chmod 750 /.snapshots

systemctl enable greetd NetworkManager bluetooth systemd-timesyncd snapper-cleanup.timer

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
    "$UHOME/.config/labwc" \
    "$UHOME/.config/foot" \
    "$UHOME/.config/fuzzel" \
    "$UHOME/.config/mako" \
    "$UHOME/.config/agyos"

cp -a "$KIT/configs/home/config/labwc/." "$UHOME/.config/labwc/"
cp -a "$KIT/configs/home/config/foot/." "$UHOME/.config/foot/"
cp -a "$KIT/configs/home/config/fuzzel/." "$UHOME/.config/fuzzel/"
cp -a "$KIT/configs/home/config/mako/." "$UHOME/.config/mako/"
cp -a "$KIT/configs/home/bash/.bash_profile" "$UHOME/.bash_profile"
cp -a "$KIT/configs/home/bash/.bashrc" "$UHOME/.bashrc"
chmod +x "$UHOME/.config/labwc/autostart"

cp -a "$KIT/scripts/." "$UHOME/.local/bin/"
chmod +x "$UHOME/.local/bin/agyos-"*

cp -a "$KIT/agente/." "$UHOME/agente/"

# Espelha o kit e a lista de pacotes em ~/sistema/ e inicia o Git.
cp -a "$KIT/packages" "$KIT/configs" "$KIT/scripts" "$KIT/docs" "$KIT/README.md" "$KIT/install.sh" "$UHOME/sistema/"
pacman -Qqe | sort > "$UHOME/sistema/pacotes-instalados.txt"

chown -R "${AGYOS_USER}:${AGYOS_USER}" "$UHOME"

su - "$AGYOS_USER" -c '
    cd ~/sistema
    git init -b main
    git config user.name "namericonunes"
    git config user.email "namericonunes@agyos.local"
    git add .
    git commit -m "AgyOS v1 — instalacao inicial"
'

rm -rf "$KIT"

# Primeiro snapshot (via --no-dbus dentro do chroot; se falhar, orienta criar no primeiro boot).
if snapper --no-dbus -c root create -c number -d "instalacao-inicial-agyos"; then
    echo "OK: primeiro snapshot do Snapper criado."
else
    echo "Aviso: crie o primeiro snapshot apos o reboot com: sudo snapper -c root create -c number -d instalacao-inicial-agyos"
fi
CHROOT
}

finish() {
    info "Instalacao base concluida!"
    cat <<EOF
Proximos passos:
  1. Desmonte e reinicie (retire o pendrive):
       umount -R /mnt && reboot
  2. Faca login no tuigreet com o usuario ${AGYOS_USER} e sua senha.
  3. No primeiro boot, como usuario comum (fora do root), instale o agy:
       curl -fsSL https://antigravity.google/cli/install.sh | bash
       agy login
  4. Instale o BrowserOS neo e registre o MCP:
       agyos-browser-update
       agyos-browser --setup-mcp
  5. Registre a primeira medicao:
       agyos-medir --save --label "primeiro-boot-limpo"

Siga o guia completo em ~/sistema/docs/roteiro-instalacao.md
EOF
}

main() {
    check_prereqs
    stage_kit
    select_disks
    partition_and_mount
    install_packages
    configure_fstab
    copy_configs_and_kit
    configure_chroot
    finish
}

main "$@"
