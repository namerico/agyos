# Pacotes do AgyOS — Reconciliação da ISO v1 (2026-12-24)

Lista reconciliada com o commit `c0535f4` e com as três listas da reunião pré-ISO de 24/12/2026. Todos os pacotes do `core`/`extra` foram conferidos ao vivo com `pacman -Si`.

## 1. Entra na base da ISO (`packages/pacotes-base.txt`)

- **Núcleo e boot:** `base`, `linux`, `linux-firmware`, `intel-ucode`, `btrfs-progs`, `dosfstools`, `efibootmgr`.
- **Rede, SSH e Bluetooth:** `networkmanager`, `openssh`, `bluez`, `bluez-utils`.
- **Áudio:** `pipewire`, `pipewire-alsa`, `pipewire-pulse`, `wireplumber` *(correção de fase 180° do microfone fica parametrizada em `agyos-mic-fix`)*.
- **Memória e snapshots:** `zram-generator`, `snapper`, `snap-pac`.
- **Tela inicial de login gráfica:** `greetd`, `greetd-regreet` (`8,59 MiB`, lembra o último usuário e usa fundo/CSS com letras grandes; substituiu `greetd-gtkgreet`), `cage` (`67 KiB`), `swaybg` (`34 KiB`).
- **Ambiente mínimo Wayland:** `labwc`, `foot`, `fuzzel`, `mako`, `waybar`, `swaylock`, `swayidle`, `wl-clipboard`, `xdg-utils` (`310,69 KiB`, `xdg-mime`/`xdg-open`), `grim`, `slurp`, `brightnessctl`, `libnotify`.
- **Vídeo Intel e dependências do BrowserOS neo:** `mesa`, `vulkan-intel`, `intel-media-driver`, `at-spi2-core` *(fornece `atk=2.62.2-1` no Arch atual)*, `gtk3`, `nss`, `alsa-lib`, `libxkbcommon`, `polkit`, `xdg-desktop-portal`, `xdg-desktop-portal-wlr`.
- **Fontes:** `noto-fonts`, `ttf-dejavu`, `ttf-jetbrains-mono-nerd`.
- **Visualizadores leves:** `imv`, `zathura`, `zathura-pdf-poppler`, `mpv`. *(Documentos também podem abrir no BrowserOS neo via `mimeapps.list`.)*
- **Busca, edição, compactação e backup:** `fd`, `ripgrep`, `fzf`, `zoxide`, `yazi`, `micro`, `poppler`, `perl-image-exiftool`, `git`, `python`, `restic`, `7zip`, `unzip`, `tar`, `jq`, `curl`, `fuse2`.
- **Automação e rede privada:** `ydotool` (restrito ao grupo `input` via udev `0660`), `tailscale` (publicação só via `tailscale serve`, nunca Funnel).
- **Sistema básico e FS secundário:** `bash-completion`, `sudo`, `nano`, `less`, `htop`, `man-db`, `ntfs-3g`, `exfatprogs`.

## 2. Base funcional baixada limpa com hash (instalador ou 1º boot)

- **`agy` (Antigravity CLI):** `https://antigravity.google/cli/install.sh` (valida SHA-512).
- **BrowserOS neo:** AppImage oficial (`browseros-ai/BrowserOS`, SHA-256 + rollback), MCP na porta **`9010`**.
- **DeskDive:** `lymvista/DeskDive` (`deskdive-x86_64-unknown-linux-gnu.tar.gz`, SHA-256) via `agyos-tools-setup --deskdive`.
- **Obscura:** `h4ckf0r0day/obscura` (`obscura-x86_64-linux.tar.gz`, SHA-256) via `agyos-tools-setup --obscura`.
- **OfficeCLI:** `iOfficeAI/OfficeCLI` (`officecli-linux-x64`, SHA-256) via `agyos-tools-setup --officecli`.

## 3. Sob demanda (`packages/pacotes-sob-demanda.txt`)

- `tesseract` + `tesseract-data-por` (OCR em português)
- `whisper-cpp` + `wtype` (ditado por voz)
- `wf-recorder` (gravação de tela com VA-API Intel)
- `rclone`, `uv`, `github-cli`, `yt-dlp`, `pandoc-cli`

Instale sob demanda com `agyos-extras` (ou `sudo pacman -S <pacote>`).

## 4. Nunca entra na ISO

- `flatpak` e `Sober`
- Binários antigos `agy.*.old`
- Cache do `pacman` (`/var/cache/pacman/pkg`)
- Perfis, cookies, credenciais, `.env`, arquivos CSV de senhas exportadas
- Vídeos, fotos ou arquivos de teste pessoais
- Hostname fixo da tailnet ou nome de usuário fixo do autor
