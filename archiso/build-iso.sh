#!/usr/bin/env bash
# build-iso.sh — Prepara /opt/agyos-kit limpo, roda varredura de vazamentos e gera a ISO UEFI do AgyOS.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
KIT_STAGE="$SCRIPT_DIR/airootfs/opt/agyos-kit"

WORK_DIR="${1:-$REPO_DIR/../agyos-iso-work}"
OUT_DIR="${2:-$REPO_DIR/../agyos-iso-out}"
STAGE_ONLY=0
if [ "${1:-}" = "--stage-only" ]; then
    STAGE_ONLY=1
fi

die() {
    echo "ERRO: $*" >&2
    exit 1
}

echo "==> Preparando kit limpo em $KIT_STAGE ..."
rm -rf "$KIT_STAGE"
mkdir -p "$KIT_STAGE"

for item in install.sh README.md packages configs scripts agente docs; do
    [ -e "$REPO_DIR/$item" ] || die "Item ausente no repositorio: $REPO_DIR/$item"
    cp -a "$REPO_DIR/$item" "$KIT_STAGE/"
done

chmod 0755 "$KIT_STAGE/install.sh"
chmod 0755 "$KIT_STAGE/scripts/agyos-"*

# Remove qualquer sobra indesejada se existir
find "$KIT_STAGE" \( -name '*.mp4' -o -name '*.mkv' -o -name '*.env' -o -name '*password*' -o -name '*cookie*' -o -name 'senhas-importar*' -o -name 'agy.*.old' \) -delete

echo "==> Varrendo perfil archiso/ por dados pessoais e segredos..."
if grep -rnI -E 'namericonunes|senhas-importar|BEGIN [A-Z ]*PRIVATE KEY|AIza[0-9A-Za-z_-]{20,}|ghp_[0-9A-Za-z]{20,}|tskey-[0-9A-Za-z_-]{10,}|@gmail\.com' \
    "$SCRIPT_DIR/airootfs" "$SCRIPT_DIR/efiboot" "$SCRIPT_DIR/packages.x86_64" "$SCRIPT_DIR/profiledef.sh"; then
    die "Varredura encontrou possivel dado pessoal ou segredo acima! Abortado."
fi

sensitive_files="$(find "$SCRIPT_DIR/airootfs" \( -name '*.mp4' -o -name '*.env' -o -name '*.pem' -o -name '*.key' -o -name 'id_rsa*' -o -name 'id_ed25519*' -o -name 'credentials.json' \))"
if [ -n "$sensitive_files" ]; then
    echo "$sensitive_files" >&2
    die "Varredura encontrou arquivo sensivel ou midia pesada em airootfs/!"
fi

echo "OK: varredura limpa (nenhum dado pessoal, credencial ou midia pesada)."

if [ "$STAGE_ONLY" -eq 1 ]; then
    echo "OK: staging concluido (--stage-only)."
    exit 0
fi

[ "$(id -u)" -eq 0 ] || die "Execute mkarchiso como root: sudo bash $0 \"$WORK_DIR\" \"$OUT_DIR\""
command -v mkarchiso >/dev/null 2>&1 || die "mkarchiso nao encontrado. Instale archiso."

[ -n "$WORK_DIR" ] && [ "$WORK_DIR" != "/" ] || die "WORK_DIR invalido: $WORK_DIR"
mkdir -p "$WORK_DIR" "$OUT_DIR"
rm -rf "${WORK_DIR:?}"/*

echo "==> Rodando mkarchiso..."
echo "    Perfil: $SCRIPT_DIR"
echo "    Work  : $WORK_DIR"
echo "    Out   : $OUT_DIR"
mkarchiso -v -w "$WORK_DIR" -o "$OUT_DIR" "$SCRIPT_DIR"

latest_iso="$(find "$OUT_DIR" -maxdepth 1 -type f -name 'agyos-*.iso' -printf '%T@ %p\n' | sort -nr | head -n 1 | cut -d' ' -f2-)"
[ -f "$latest_iso" ] || die "ISO nao encontrada em $OUT_DIR apos mkarchiso."

(
    cd "$OUT_DIR"
    sha256sum "$(basename "$latest_iso")" > "$(basename "$latest_iso").sha256"
    sha256sum -c "$(basename "$latest_iso").sha256"
)

echo ""
echo "=============================================="
echo "  ISO do AgyOS gerada com sucesso!"
echo "=============================================="
ls -lh "$latest_iso" "${latest_iso}.sha256"
cat "${latest_iso}.sha256"
