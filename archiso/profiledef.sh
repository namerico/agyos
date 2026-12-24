#!/usr/bin/env bash
# shellcheck disable=SC2034

iso_name="agyos"
iso_label="AGYOS_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="AgyOS <https://github.com/namerico/agyos>"
iso_application="AgyOS Live Installer (UEFI)"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%Y.%m.%d)}" +%Y.%m.%d)"
install_dir="arch"
bootmodes=('uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '15' '-b' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/opt/agyos-kit"]="0:0:755"
  ["/opt/agyos-kit/install.sh"]="0:0:755"
)
