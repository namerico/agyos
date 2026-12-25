#!/usr/bin/env bash
# install.sh — Instalador guiado e retomavel do AgyOS (ISO live do Arch / UEFI).
# 100% generico: pergunta usuario, hostname (padrao: agyos), Wi-Fi e senhas.
# Travas:
#   - Nova instalacao exige dupla confirmacao antes de apagar o SSD.
#   - Modo retomada (--resume) NAO reparticiona nem apaga nada que ja foi instalado.
#   - HD secundario (/mnt/arquivo) NUNCA e formatado.
set -euo pipefail

KIT_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT_DIR="/root/agyos-kit"
STATE_FILE="/mnt/var/lib/agyos-install.state"
AGYOS_USER=""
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
  (sem opcao)  Inicia instalador guiado (detecta instalacao parcial em /mnt)
  --resume     Retoma instalacao existente sem reparticionar nem formatar o SSD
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
    if ! grep -qxF "DONE:$1" "$STATE_FILE"; then
        printf 'DONE:%s\n' "$1" >> "$STATE_FILE"
    fi
}

is_done() {
    [ -f "$STATE_FILE" ] && grep -qxF "DONE:$1" "$STATE_FILE"
}

save_kv() {
    local k="$1" v="$2"
    mkdir -p "$(dirname "$STATE_FILE")"
    touch "$STATE_FILE"
    if grep -q "^${k}=" "$STATE_FILE"; then
        sed -i "s|^${k}=.*|${k}=${v}|" "$STATE_FILE"
    else
        printf '%s=%s\n' "$k" "$v" >> "$STATE_FILE"
    fi
}

load_kv() {
    local k="$1"
    [ -f "$STATE_FILE" ] && awk -F= -v key="$k" '$1 == key { print $2; exit }' "$STATE_FILE" || true
}

check_prereqs() {
    [ "$(id -u)" -eq 0 ] || die "Execute como root a partir da ISO live do AgyOS/Arch em UEFI."
    [ -d /sys/firmware/efi/efivars ] || die "Boot nao esta em modo UEFI. Reinicie em modo UEFI."

    local req
    for req in \
        "$KIT_SRC/packages/pacotes-base.txt" \
        "$KIT_SRC/packages/pacotes-sob-demanda.txt" \
        "$KIT_SRC/configs/boot/loader.conf" \
        "$KIT_SRC/configs/boot/agyos.conf.template" \
        "$KIT_SRC/configs/etc/sudoers.d/agyos.template" \
        "$KIT_SRC/configs/etc/snapper/configs/root.template" \
        "$KIT_SRC/configs/etc/greetd/config.toml" \
        "$KIT_SRC/configs/etc/greetd/regreet.toml" \
        "$KIT_SRC/configs/etc/greetd/regreet.css" \
        "$KIT_SRC/configs/etc/greetd/agyos-login.jpg" \
        "$KIT_SRC/configs/etc/udev/rules.d/80-ydotool.rules" \
        "$KIT_SRC/configs/etc/pipewire/10-mic-phase-fix.conf.template" \
        "$KIT_SRC/configs/home/config/systemd/user/ydotoold.service" \
        "$KIT_SRC/configs/home/config/waybar/config" \
        "$KIT_SRC/configs/home/config/waybar/style.css" \
        "$KIT_SRC/configs/home/config/swaylock/config" \
        "$KIT_SRC/configs/home/config/mimeapps.list" \
        "$KIT_SRC/configs/home/config/user-dirs.dirs" \
        "$KIT_SRC/configs/home/local/share/applications/browseros-neo.desktop" \
        "$KIT_SRC/scripts/agyos-session" \
        "$KIT_SRC/scripts/agyos-browser" \
        "$KIT_SRC/scripts/agyos-browser-update" \
        "$KIT_SRC/scripts/agyos-menu" \
        "$KIT_SRC/scripts/agyos-tools-setup" \
        "$KIT_SRC/scripts/agyos-extras" \
        "$KIT_SRC/scripts/agyos-mic-fix" \
        "$KIT_SRC/scripts/agyos-mcp-bridge" \
        "$KIT_SRC/scripts/agyos-tailscale-setup" \
        "$KIT_SRC/agente/AGENTS.md"; do
        [ -e "$req" ] || die "Arquivo obrigatorio ausente no kit: $req"
    done

    local tool
    for tool in lsblk blkid sfdisk mkfs.fat mkfs.btrfs pacstrap genfstab arch-chroot; do
        command -v "$tool" >/dev/null 2>&1 || die "Ferramenta ausente no ambiente live: $tool"
    done

    loadkeys "$KEYMAP" || true
    ensure_network
    timedatectl set-ntp true || true
}

ensure_network() {
    info "Verificando conexao com a internet..."
    if curl -fsI --max-time 6 https://archlinux.org >/dev/null 2>&1; then
        echo "OK: internet disponivel."
        return 0
    fi

    echo "Sem conexao detectada."
    if command -v iwctl >/dev/null 2>&1; then
        printf "Deseja configurar o Wi-Fi agora com iwctl? [S/n] "
        read -r use_wifi
        case "$use_wifi" in
            n|N|nao|NAO) ;;
            *)
                local dev ssid
                iwctl device list || true
                printf "Interface Wi-Fi (ex.: wlan0): "
                read -r dev
                if [ -n "$dev" ]; then
                    iwctl station "$dev" scan || true
                    sleep 2
                    iwctl station "$dev" get-networks || true
                    printf "Nome da rede (SSID): "
                    read -r ssid
                    if [ -n "$ssid" ]; then
                        iwctl station "$dev" connect "$ssid" || true
                        sleep 3
                    fi
                fi
                ;;
        esac
    fi

    if ! curl -fsI --max-time 8 https://archlinux.org >/dev/null 2>&1; then
        die "Ainda sem internet. Conecte o cabo ou Wi-Fi (iwctl) e rode novamente."
    fi
    echo "OK: conectado."
}

stage_kit() {
    info "Copiando kit para area segura fora de /mnt ($KIT_DIR)..."
    if [ "$KIT_SRC" = "$KIT_DIR" ]; then
        return 0
    fi
    rm -rf "$KIT_DIR" || die "Nao foi possivel limpar $KIT_DIR."
    mkdir -p "$KIT_DIR" || die "Nao foi possivel criar $KIT_DIR."
    cp -a "$KIT_SRC/." "$KIT_DIR/" || die "Falha ao copiar o kit para $KIT_DIR. Nenhum disco foi alterado."
    [ -f "$KIT_DIR/packages/pacotes-base.txt" ] || die "Copia do kit incompleta em $KIT_DIR."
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
            n|N|nao|NAO) MODE="fresh" ;;
            *) MODE="resume"; return 0 ;;
        esac
    fi

    echo ""
    echo "=============================================="
    echo "  AgyOS — Instalador guiado (Linux para IA)"
    echo "=============================================="
    echo "  [1] Nova instalacao (apaga o disco escolhido com trava dupla)"
    echo "  [2] Retomar instalacao existente (NAO apaga nem reparticiona)"
    echo "  [3] Sair para o terminal"
    printf "Opcao [1/2/3]: "
    read -r opt
    case "$opt" in
        1) MODE="fresh" ;;
        2) MODE="resume" ;;
        3) echo "Saindo para o terminal. Nada foi alterado."; exit 0 ;;
        *) die "Opcao invalida: $opt. Nada foi alterado." ;;
    esac
}

ask_identity() {
    local saved_user saved_host
    saved_user="$(load_kv "AGYOS_USER")"
    saved_host="$(load_kv "AGYOS_HOST")"

    if [ -n "$saved_user" ] && [ "$MODE" = "resume" ]; then
        AGYOS_USER="$saved_user"
        echo "Usuario salvo na instalacao anterior: $AGYOS_USER"
    else
        while true; do
            printf "Nome do usuario principal (minusculas, sem espacos, ex.: joao): "
            read -r AGYOS_USER
            if [[ "$AGYOS_USER" =~ ^[a-z_][a-z0-9_-]{0,30}$ ]] && [ "$AGYOS_USER" != "root" ]; then
                break
            fi
            echo "Nome invalido. Use apenas letras minusculas, numeros, '_' ou '-' (nao use 'root')."
        done
    fi

    if [ -n "$saved_host" ] && [ "$MODE" = "resume" ]; then
        AGYOS_HOST="$saved_host"
        echo "Hostname salvo na instalacao anterior: $AGYOS_HOST"
    else
        printf "Hostname do computador [agyos]: "
        read -r input_host
        AGYOS_HOST="${input_host:-agyos}"
        if ! [[ "$AGYOS_HOST" =~ ^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$ ]]; then
            die "Hostname invalido: $AGYOS_HOST"
        fi
    fi

    printf "Fuso horario [%s]: " "$TIMEZONE"
    read -r input_tz
    if [ -n "$input_tz" ]; then
        TIMEZONE="$input_tz"
    fi
}

select_disks_fresh() {
    info "Discos e particoes detectados:"
    lsblk -o NAME,PATH,SIZE,TYPE,TRAN,MODEL,FSTYPE,LABEL,MOUNTPOINTS
    echo ""

    printf "Digite o caminho do disco alvo a APAGAR (ex.: /dev/sda ou /dev/vda): "
    read -r SSD_DISK
    [ -b "$SSD_DISK" ] || die "Dispositivo invalido: $SSD_DISK"

    local disk_type
    disk_type="$(lsblk -dn -o TYPE "$SSD_DISK" 2>/dev/null || true)"
    [ "$disk_type" = "disk" ] || die "$SSD_DISK nao e um disco inteiro (tipo: ${disk_type:-desconhecido})."

    local ssd_model ssd_size
    ssd_model="$(lsblk -dn -o MODEL "$SSD_DISK" 2>/dev/null | xargs || echo "desconhecido")"
    ssd_size="$(lsblk -dn -o SIZE "$SSD_DISK" 2>/dev/null | xargs || echo "desconhecido")"

    echo ""
    echo "DISCO ALVO SELECIONADO: $SSD_DISK ($ssd_size — $ssd_model)"
    echo "Particoes atuais que serao APAGADAS:"
    lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS "$SSD_DISK"
    echo ""

    printf "TRAVA 1/2 — Redigite exatamente o caminho do disco (%s): " "$SSD_DISK"
    read -r confirm_path
    [ "$confirm_path" = "$SSD_DISK" ] || die "Confirmacao divergente. Nada foi alterado."

    printf "TRAVA 2/2 — Digite exatamente 'APAGAR TODO O SSD' para continuar: "
    read -r confirm_phrase
    [ "$confirm_phrase" = "APAGAR TODO O SSD" ] || die "Frase incorreta. Nada foi alterado."

    echo ""
    printf "Particao do HD secundario para /mnt/arquivo (ou Enter para pular): "
    read -r DATA_PART
    DATA_FSTAB_LINE=""
    if [ -n "$DATA_PART" ]; then
        [ -b "$DATA_PART" ] || die "Particao invalida para /mnt/arquivo: $DATA_PART"
        local data_parent
        data_parent="/dev/$(lsblk -dn -o PKNAME "$DATA_PART" 2>/dev/null || true)"
        if [ "$DATA_PART" = "$SSD_DISK" ] || [ "$data_parent" = "$SSD_DISK" ]; then
            die "Recusado: $DATA_PART pertence ao disco alvo ($SSD_DISK)."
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
            *)
                opts="defaults,nofail,noatime,x-systemd.device-timeout=5"
                ;;
        esac

        DATA_FSTAB_LINE="UUID=${data_uuid}  /mnt/arquivo  ${data_fs}  ${opts}  0 0"
        echo "Entrada /etc/fstab (HD NAO sera formatado): $DATA_FSTAB_LINE"
        printf "Confirmar? [s/N] "
        read -r ok_data
        case "$ok_data" in
            s|S|sim|SIM) ;;
            *) die "Cancelado antes de alterar qualquer disco." ;;
        esac
    fi
}

resume_mount() {
    info "Retomando instalacao sem formatar nenhum disco..."
    if mountpoint -q /mnt && [ "$(findmnt -no FSTYPE /mnt 2>/dev/null || true)" = "btrfs" ]; then
        ROOT_PART="$(findmnt -no SOURCE /mnt | sed 's/\[.*\]$//')"
        EFI_PART="$(findmnt -no SOURCE /mnt/boot 2>/dev/null || true)"
        echo "Reaproveitando /mnt ja montado ($ROOT_PART)."
    else
        lsblk -o NAME,PATH,SIZE,TYPE,TRAN,MODEL,FSTYPE,LABEL,MOUNTPOINTS
        echo ""
        printf "Particao raiz Btrfs ja criada (ex.: /dev/sda2 ou /dev/vda2): "
        read -r ROOT_PART
        [ -b "$ROOT_PART" ] || die "Particao invalida: $ROOT_PART"
        [ "$(blkid -s TYPE -o value "$ROOT_PART" || true)" = "btrfs" ] || die "$ROOT_PART nao e Btrfs."

        printf "Particao EFI FAT32 ja criada (ex.: /dev/sda1 ou /dev/vda1): "
        read -r EFI_PART
        [ -b "$EFI_PART" ] || die "Particao EFI invalida: $EFI_PART"
        [ "$(blkid -s TYPE -o value "$EFI_PART" || true)" = "vfat" ] || die "$EFI_PART nao e FAT32."

        local btrfs_opts="noatime,compress=zstd:3,space_cache=v2"
        umount -R /mnt 2>/dev/null || true
        mount -o "${btrfs_opts},subvol=@" "$ROOT_PART" /mnt || die "Falha ao montar @."
        mkdir -p /mnt/home /mnt/.snapshots /mnt/boot /mnt/mnt/arquivo
        mount -o "${btrfs_opts},subvol=@home" "$ROOT_PART" /mnt/home || die "Falha ao montar @home."
        mount -o "${btrfs_opts},subvol=@snapshots" "$ROOT_PART" /mnt/.snapshots || die "Falha ao montar @snapshots."
        mount "$EFI_PART" /mnt/boot || die "Falha ao montar EFI em /mnt/boot."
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
    save_kv "AGYOS_USER" "$AGYOS_USER"
    save_kv "AGYOS_HOST" "$AGYOS_HOST"
    save_kv "TIMEZONE" "$TIMEZONE"

    if is_done "packages_installed" || { [ "$MODE" = "resume" ] && [ -x /mnt/usr/bin/pacman ] && [ -x /mnt/usr/bin/regreet ] && [ -x /mnt/usr/bin/waybar ] && [ -x /mnt/usr/bin/ydotool ] && [ -x /mnt/usr/bin/tailscale ]; }; then
        info "Pacotes base ja instalados em /mnt — pulando pacstrap."
        mark_done "packages_installed"
        return 0
    fi
    info "Instalando pacotes base (packages/pacotes-base.txt)..."
    install -Dm0644 "$KIT_DIR/configs/etc/vconsole.conf" /mnt/etc/vconsole.conf
    mapfile -t pkgs < <(grep -vE '^\s*(#|$)' "$KIT_DIR/packages/pacotes-base.txt")
    [ "${#pkgs[@]}" -gt 0 ] || die "Lista de pacotes vazia."
    pacstrap -K /mnt "${pkgs[@]}"
    mark_done "packages_installed"
}

configure_fstab() {
    if is_done "fstab_done" || { [ "$MODE" = "resume" ] && [ -s /mnt/etc/fstab ] && grep -qE 'subvol=/?@([,[:space:]]|$)' /mnt/etc/fstab; }; then
        info "/etc/fstab ja preenchido — mantendo."
        mark_done "fstab_done"
        return 0
    fi
    info "Gerando /etc/fstab..."
    genfstab -U /mnt >> /mnt/etc/fstab
    if [ -n "$DATA_FSTAB_LINE" ]; then
        printf '\n# HD secundario (preservado, nunca formatado pelo instalador)\n%s\n' \
            "$DATA_FSTAB_LINE" >> /mnt/etc/fstab
    fi
    mark_done "fstab_done"
}

copy_configs_and_kit() {
    info "Copiando configuracoes de sistema, tela de login ReGreet e boot..."
    install -d /mnt/etc/greetd /mnt/etc/systemd/journald.conf.d /mnt/etc/sudoers.d \
               /mnt/etc/snapper/configs /mnt/etc/conf.d /mnt/etc/NetworkManager/conf.d \
               /mnt/etc/udev/rules.d /mnt/etc/pipewire /mnt/boot/loader/entries

    install -m 0644 "$KIT_DIR/configs/etc/greetd/config.toml" /mnt/etc/greetd/config.toml
    install -m 0644 "$KIT_DIR/configs/etc/greetd/regreet.toml" /mnt/etc/greetd/regreet.toml
    install -m 0644 "$KIT_DIR/configs/etc/greetd/regreet.css" /mnt/etc/greetd/regreet.css
    install -m 0644 "$KIT_DIR/configs/etc/greetd/agyos-login.jpg" /mnt/etc/greetd/agyos-login.jpg
    install -m 0644 "$KIT_DIR/configs/etc/systemd/zram-generator.conf" /mnt/etc/systemd/zram-generator.conf
    install -m 0644 "$KIT_DIR/configs/etc/systemd/journald.conf.d/agyos.conf" /mnt/etc/systemd/journald.conf.d/agyos.conf
    install -m 0644 "$KIT_DIR/configs/etc/locale.conf" /mnt/etc/locale.conf
    install -m 0644 "$KIT_DIR/configs/etc/vconsole.conf" /mnt/etc/vconsole.conf
    install -m 0644 "$KIT_DIR/configs/etc/NetworkManager/conf.d/agyos.conf" /mnt/etc/NetworkManager/conf.d/agyos.conf
    install -m 0644 "$KIT_DIR/configs/etc/udev/rules.d/80-ydotool.rules" /mnt/etc/udev/rules.d/80-ydotool.rules
    install -m 0644 "$KIT_DIR/configs/etc/pipewire/10-mic-phase-fix.conf.template" /mnt/etc/pipewire/10-mic-phase-fix.conf.template

    sed "s/__AGYOS_USER__/${AGYOS_USER}/g" \
        "$KIT_DIR/configs/etc/sudoers.d/agyos.template" \
        > /mnt/etc/sudoers.d/agyos
    chmod 0440 /mnt/etc/sudoers.d/agyos

    sed "s/__AGYOS_USER__/${AGYOS_USER}/g" \
        "$KIT_DIR/configs/etc/snapper/configs/root.template" \
        > /mnt/etc/snapper/configs/root
    chmod 0640 /mnt/etc/snapper/configs/root

    printf 'SNAPPER_CONFIGS="root"\n' > /mnt/etc/conf.d/snapper

    install -m 0644 "$KIT_DIR/configs/boot/loader.conf" /mnt/boot/loader/loader.conf
    sed "s/__ROOT_PARTUUID__/${ROOT_PARTUUID}/g" \
        "$KIT_DIR/configs/boot/agyos.conf.template" \
        > /mnt/boot/loader/entries/agyos.conf

    rm -rf /mnt/root/.agyos-kit-stage
    cp -a "$KIT_DIR" /mnt/root/.agyos-kit-stage
    mark_done "configs_copied"
}

configure_chroot() {
    info "Configurando sistema no arch-chroot (script em arquivo, /dev/tty livre para senhas)..."

    cat > /mnt/root/.agyos-chroot.sh <<'CHROOT'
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

sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers
visudo -cf /etc/sudoers
visudo -cf /etc/sudoers.d/agyos

bootctl install
chmod 750 /.snapshots

# tailscaled sobe pronto para o login guiado no primeiro boot (nunca roda tailscale up automatico).
systemctl enable greetd NetworkManager bluetooth systemd-timesyncd snapper-cleanup.timer tailscaled sshd

# Pre-configura diretorios do ReGreet e lembra o usuario criado ja no primeiro boot.
install -d -m 0755 -o greeter -g greeter /var/lib/regreet /var/cache/regreet /var/log/regreet
cat > /var/lib/regreet/state.toml <<STATE
last_user = "${AGYOS_USER}"
last_session = "labwc"
STATE
chown greeter:greeter /var/lib/regreet/state.toml
chmod 0644 /var/lib/regreet/state.toml

UHOME="/home/${AGYOS_USER}"
KIT="/root/.agyos-kit-stage"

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
    "$UHOME/.local/opt/officecli" \
    "$UHOME/.local/share/applications" \
    "$UHOME/.config/labwc" \
    "$UHOME/.config/foot" \
    "$UHOME/.config/fuzzel" \
    "$UHOME/.config/mako" \
    "$UHOME/.config/waybar" \
    "$UHOME/.config/swaylock" \
    "$UHOME/.config/agyos" \
    "$UHOME/.config/systemd/user" \
    "$UHOME/.config/pipewire/pipewire.conf.d"

cp -a "$KIT/configs/home/config/labwc/." "$UHOME/.config/labwc/"
cp -a "$KIT/configs/home/config/foot/." "$UHOME/.config/foot/"
cp -a "$KIT/configs/home/config/fuzzel/." "$UHOME/.config/fuzzel/"
cp -a "$KIT/configs/home/config/mako/." "$UHOME/.config/mako/"
cp -a "$KIT/configs/home/config/waybar/." "$UHOME/.config/waybar/"
cp -a "$KIT/configs/home/config/swaylock/." "$UHOME/.config/swaylock/"
cp -a "$KIT/configs/home/config/mimeapps.list" "$UHOME/.config/mimeapps.list"
cp -a "$KIT/configs/home/config/user-dirs.dirs" "$UHOME/.config/user-dirs.dirs"
printf 'enabled=False\n' > "$UHOME/.config/user-dirs.conf"
cp -a "$KIT/configs/home/config/systemd/user/ydotoold.service" "$UHOME/.config/systemd/user/ydotoold.service"
cp -a "$KIT/configs/home/local/share/applications/browseros-neo.desktop" "$UHOME/.local/share/applications/browseros-neo.desktop"
cp -a "$KIT/configs/home/bash/.bash_profile" "$UHOME/.bash_profile"
cp -a "$KIT/configs/home/bash/.bashrc" "$UHOME/.bashrc"
chmod +x "$UHOME/.config/labwc/autostart"

# Define pasta de downloads do BrowserOS neo como ~/downloads (sem criar ~/Downloads).
mkdir -p "$UHOME/.config/browser-claw/Default"
cat > "$UHOME/.config/browser-claw/Default/Preferences" <<PREFS
{"download":{"default_directory":"${UHOME}/downloads","prompt_for_download":false},"savefile":{"default_directory":"${UHOME}/downloads"}}
PREFS

cp -a "$KIT/scripts/." "$UHOME/.local/bin/"
chmod +x "$UHOME/.local/bin/agyos-"*

cp -a "$KIT/agente/." "$UHOME/agente/"

cp -a "$KIT/packages" "$KIT/configs" "$KIT/scripts" "$KIT/docs" "$KIT/README.md" "$KIT/install.sh" "$UHOME/sistema/"
pacman -Qqe | sort > "$UHOME/sistema/pacotes-instalados.txt"

chown -R "${AGYOS_USER}:${AGYOS_USER}" "$UHOME"

# shellcheck disable=SC2016
su - "$AGYOS_USER" -c '
    cd ~/sistema
    if [ ! -d .git ]; then
        git init -b main
    fi
    git config user.name "$(id -un)"
    git config user.email "$(id -un)@$(cat /etc/hostname).local"
    git add .
    if ! git diff --cached --quiet; then
        git commit -m "AgyOS — instalacao inicial"
    fi
'

rm -rf "$KIT"

if snapper --no-dbus -c root create -c number -d "instalacao-inicial-agyos"; then
    echo "OK: primeiro snapshot do Snapper criado."
else
    echo "Aviso: crie o primeiro snapshot apos o reboot com: sudo snapper -c root create -c number -d instalacao-inicial-agyos"
fi
CHROOT

    chmod 700 /mnt/root/.agyos-chroot.sh
    arch-chroot /mnt /bin/bash /root/.agyos-chroot.sh "$AGYOS_USER" "$AGYOS_HOST" "$TIMEZONE" "$UID_USER" "$GID_USER"
    rm -f /mnt/root/.agyos-chroot.sh
    mark_done "chroot_done"
}

optional_agent_tools() {
    echo ""
    printf "Deseja baixar ja (como usuario %s, sem login pessoal) agy + BrowserOS neo + Obscura + DeskDive + OfficeCLI? [S/n] " "$AGYOS_USER"
    read -r do_tools
    case "$do_tools" in
        n|N|nao|NAO)
            echo "Pulado. Voce pode rodar no primeiro boot."
            return 0
            ;;
    esac

    # Cada ferramenta roda isolada: se uma falhar, as outras continuam.
    # shellcheck disable=SC2016
    arch-chroot /mnt su - "$AGYOS_USER" -c '
        export PATH="$HOME/.local/bin:$PATH"
        ok_list=()
        fail_list=()

        run_step() {
            local name="$1" retry="$2"
            shift 2
            echo ""
            echo "==> Instalando ${name}..."
            if "$@"; then
                ok_list+=("$name")
                echo "OK: ${name}"
            else
                fail_list+=("${name} (repita: ${retry})")
                echo "FALHA: ${name} — seguindo para a proxima ferramenta." >&2
            fi
        }

        run_step "Antigravity CLI (agy)" "curl -fsSL https://antigravity.google/cli/install.sh | bash" \
            bash -c "set -o pipefail; curl -fsSL https://antigravity.google/cli/install.sh | bash"

        run_step "BrowserOS neo" "agyos-browser-update" \
            agyos-browser-update --yes

        if [ -x "$HOME/.local/bin/agy" ]; then
            run_step "MCP browseros-neo (9010)" "agyos-browser --setup-mcp" \
                agy mcp add --type http browseros-neo http://127.0.0.1:9010/mcp
        else
            fail_list+=("MCP browseros-neo (repita apos instalar agy: agyos-browser --setup-mcp)")
        fi

        run_step "Obscura" "agyos-tools-setup --obscura" \
            agyos-tools-setup --obscura --yes

        run_step "DeskDive" "agyos-tools-setup --deskdive" \
            agyos-tools-setup --deskdive --yes

        run_step "OfficeCLI" "agyos-tools-setup --officecli" \
            agyos-tools-setup --officecli --yes

        echo ""
        echo "=== Resumo das ferramentas opcionais ==="
        if [ "${#ok_list[@]}" -gt 0 ]; then
            echo "Instaladas:"
            for item in "${ok_list[@]}"; do echo "  [OK] $item"; done
        fi
        if [ "${#fail_list[@]}" -gt 0 ]; then
            echo "Falharam (nao travam o boot):"
            for item in "${fail_list[@]}"; do echo "  [FALHA] $item"; done
        else
            echo "Todas as ferramentas opcionais foram instaladas."
        fi
    '
}

finish() {
    info "Sincronizando dados gravados no disco (sync)..."
    sync
    info "Instalacao do AgyOS concluida!"
    cat <<EOF
Proximos passos (primeiro boot limpo):
  1. Desmonte e reinicie (remova a midia de instalacao):
       umount -R /mnt && reboot
  2. Faca login na tela grafica do AgyOS com usuario '${AGYOS_USER}' e sua senha.
  3. Quando quiser conectar contas (sempre guiado por voce):
       agy login
       agyos-tailscale-setup --login
       agyos-tailscale-setup --enable
       systemctl --user enable --now ydotoold.service
  4. Se o microfone interno tiver canais em fase invertida:
       agyos-mic-fix --apply
  5. Para registrar medicoes contra as metas:
       agyos-medir --save --label "primeiro-boot-limpo"
EOF
}

main() {
    check_prereqs
    stage_kit
    choose_mode
    if [ "$MODE" = "resume" ]; then
        resume_mount
        ask_identity
    else
        ask_identity
        select_disks_fresh
        partition_and_mount
    fi
    install_packages
    configure_fstab
    copy_configs_and_kit
    configure_chroot
    optional_agent_tools
    finish
}

main "$@"
