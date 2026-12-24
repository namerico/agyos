# Pacotes do AgyOS v1

Conferidos ao vivo com `pacman -Si` em **2026-12-23** nos repositórios `core` e `extra` do Arch Linux (`69` pacotes, `0` ausentes).

> O `linux-firmware` hoje é um meta-pacote. A soma de tamanho **instalado** dos pacotes listados abaixo (sem contar dependências transitivas do `base`, `mesa`, `yazi` etc.) fica em torno de **~1,15 GiB**; o sistema completo instalado no SSD tende a ficar entre **2,2 e 3,2 GiB** antes do BrowserOS neo (~213 MiB) e do `agy` (~353 MiB), bem abaixo da meta de **12 GB**.

## 1. Base e boot

| Pacote | Repo | Versão checada | Download | Instalado | Por que entra |
|---|---|---|---:|---:|---|
| `base` | core | `3-3` | 2,34 KiB | 0 KiB* | Meta-pacote mínimo do Arch (`systemd`, `bootctl`, `bash`, `coreutils`, `pacman`). |
| `linux` | core | `7.3.6.arch1-2` | 151,25 MiB | 151,62 MiB | Kernel padrão (decisão aprovada). |
| `linux-firmware` | core | `20261124-1` | 2,52 KiB | 0 KiB* | Meta-pacote com firmwares de Wi-Fi/BT/GPU. Entra inteiro na v1 porque não confirmamos ainda o chipset Wi-Fi exato do IdeaPad 320-14IKB. |
| `intel-ucode` | extra | `20261110-1` | 13,33 MiB | 34,32 MiB | Microcode atualizado para o Core i3-6006U (Skylake). |
| `btrfs-progs` | core | `7.3-1` | 1,29 MiB | 6,78 MiB | Criar e manter filesystem Btrfs com subvolumes `@`, `@home` e `@snapshots`. |
| `dosfstools` | core | `4.2-5` | 135,52 KiB | 409,22 KiB | Formatar e verificar a partição EFI (FAT32). |
| `efibootmgr` | core | `18-4` | 30,67 KiB | 83,85 KiB | Registrar a entrada do `systemd-boot` na UEFI. |

\* Meta-pacotes mostram `0 KiB` próprios; o peso real vem das dependências (`linux-firmware` soma ~432 MiB entre todos os fabricantes).

## 2. Rede e Bluetooth

| Pacote | Repo | Versão checada | Download | Instalado | Por que entra |
|---|---|---|---:|---:|---|
| `networkmanager` | extra | `1.58.1-3` | 4,04 MiB | 18,09 MiB | Gerenciamento de Wi-Fi/Ethernet via `nmcli`, sem applet gráfico. |
| `bluez` | extra | `5.88-1` | 708,71 KiB | 1,81 MiB | Pilha Bluetooth 4.1 do IdeaPad. |
| `bluez-utils` | extra | `5.88-1` | 1,17 MiB | 3,79 MiB | `bluetoothctl` para o agente parear dispositivos no terminal. |

## 3. Áudio

| Pacote | Repo | Versão checada | Download | Instalado | Por que entra |
|---|---|---|---:|---:|---|
| `pipewire` | extra | `1:1.6.12-1` | 279,88 KiB | 1,30 MiB | Servidor de áudio moderno e leve. |
| `pipewire-alsa` | extra | `1:1.6.12-1` | 5,29 KiB | 1,19 KiB | Compatibilidade com apps ALSA. |
| `pipewire-pulse` | extra | `1:1.6.12-1` | 218,43 KiB | 566,07 KiB | Compatibilidade com Chromium/BrowserOS neo via PulseAudio API. |
| `wireplumber` | extra | `0.5.19-1` | 315,79 KiB | 1,32 MiB | Gerenciador de sessão do PipeWire (`wpctl` para volume). |

## 4. Memória e snapshots

| Pacote | Repo | Versão checada | Download | Instalado | Por que entra |
|---|---|---|---:|---:|---|
| `zram-generator` | extra | `1.2.1-1` | 332,02 KiB | 767,73 KiB | Cria swap comprimido em RAM (zstd) sem partição de swap. |
| `snapper` | extra | `0.13.2-2` | 1018,68 KiB | 3,71 MiB | Snapshots Btrfs e histórico de mudanças. |
| `snap-pac` | extra | `3.0.1-3` | 18,34 KiB | 35,86 KiB | Hooks do pacman que disparam snapshot pre/post automaticamente. |

## 5. Login e ambiente gráfico mínimo

| Pacote | Repo | Versão checada | Download | Instalado | Por que entra |
|---|---|---|---:|---:|---|
| `greetd` | extra | `0.10.3-2` | 282,84 KiB | 650,15 KiB | Login com senha, sem autologin e sem display manager pesado. |
| `greetd-tuigreet` | extra | `0.11.2-1` | 1,10 MiB | 3,28 MiB | Tela de login em texto limpo com suporte ao teclado ABNT2. |
| `labwc` | extra | `0.20.3-2` | 290,97 KiB | 686,56 KiB | Compositor Wayland mínimo (usa `systemd-logind` via `libseat`). |
| `foot` | extra | `1.28.0-2` | 340,19 KiB | 812,19 KiB | Terminal Wayland muito leve para rodar o `agy` em tela cheia. |
| `fuzzel` | extra | `1.15.0-3` | 136,35 KiB | 327,65 KiB | Lançador rápido sob demanda (`Alt+Space` / `Super+Space`). |
| `mako` | extra | `1.11.0-1` | 56,30 KiB | 140,69 KiB | Daemon de notificações Wayland mínimo. |
| `wl-clipboard` | extra | `1:2.3.0-1` | 31,01 KiB | 100,63 KiB | `wl-copy` / `wl-paste` no terminal e no agente. |
| `grim` | extra | `1.5.0-2` | 18,93 KiB | 45,97 KiB | Captura de tela Wayland. |
| `slurp` | extra | `1.5.0-2` | 18,35 KiB | 38,55 KiB | Seleção de área para captura de tela. |
| `brightnessctl` | extra | `0.5.1-3` | 11,07 KiB | 28,38 KiB | Controle de brilho da tela 14" pelo terminal/teclas. |
| `libnotify` | extra | `0.8.9-1` | 41,26 KiB | 172,51 KiB | Comando `notify-send` para alertas de backup, erro e browser no `mako`. |

## 6. Vídeo Intel HD 520, dependências do BrowserOS neo e portais

| Pacote | Repo | Versão checada | Download | Instalado | Por que entra |
|---|---|---|---:|---:|---|
| `mesa` | extra | `1:26.3.1-3` | 13,74 MiB | 54,62 MiB | OpenGL e base gráfica do compositor e do BrowserOS neo. |
| `vulkan-intel` | extra | `1:26.3.1-3` | 5,26 MiB | 43,72 MiB | Vulkan para a Intel HD 520. |
| `intel-media-driver` | extra | `26.3.5-1` | 7,73 MiB | 41,45 MiB | Aceleração de vídeo VA-API (Broadwell+), alivia a CPU de 2 núcleos. |
| `at-spi2-core` | extra | `2.62.2-1` | 593,12 KiB | 4,04 MiB | **Fornece `atk` (`atk=2.62.2-1`) e `at-spi2-atk` no Arch atual.** Necessário para o AppImage do BrowserOS neo (Chromium) iniciar sem erro de biblioteca ausente. |
| `gtk3` | extra | `1:3.24.52-2` | 8,93 MiB | 53,22 MiB | Toolkit gráfico exigido pelo Chromium/BrowserOS neo (janelas, cursores, menus e seletor de arquivos). |
| `nss` | core | `3.134-1` | 1,74 MiB | 5,48 MiB | Pilha de certificados e TLS (Network Security Services) usada pelo BrowserOS neo. |
| `alsa-lib` | extra | `1.2.16.1-1` | 527,38 KiB | 1,75 MiB | Biblioteca base de áudio exigida pelo binário do BrowserOS neo. |
| `libxkbcommon` | extra | `1.13.2-1` | 281,39 KiB | 1,05 MiB | Tratamento de layout de teclado (ABNT2) no Chromium/Wayland. |
| `polkit` | extra | `128-1` | 427,39 KiB | 2,00 MiB | Autorização necessária por `NetworkManager` e portais do sistema. |
| `xdg-desktop-portal` | extra | `1.22.1-2` | 448,43 KiB | 1,83 MiB | Integração de seletor de arquivos/compartilhamento para Chromium. |
| `xdg-desktop-portal-wlr` | extra | `0.8.4-1` | 53,12 KiB | 126,19 KiB | Backend wlroots/labwc dos portais. |

## 7. Fontes mínimas

| Pacote | Repo | Versão checada | Download | Instalado | Por que entra |
|---|---|---|---:|---:|---|
| `noto-fonts` | extra | `1:2026.12.01-1` | 27,84 MiB | 106,82 MiB | Cobertura boa para sites no BrowserOS neo e acentuação PT-BR. |
| `ttf-dejavu` | extra | `2.37+18+g9b5d1b2f-8` | 2,61 MiB | 9,79 MiB | Fallback clássico e leve para terminal/apps. |
| `ttf-jetbrains-mono-nerd` | extra | `3.5.1-2` | 11,11 MiB | 231,92 MiB | Fonte legível no `foot` 1366×768 com ícones para `yazi` e `agy`. |

## 8. Busca, arquivos e extração para o agente

| Pacote | Repo | Versão checada | Download | Instalado | Por que entra |
|---|---|---|---:|---:|---|
| `fd` | extra | `10.5.2-1` | 1,17 MiB | 3,48 MiB | Busca rápida de arquivos para o agente e terminal. |
| `ripgrep` | extra | `16.0.0-1` | 1,40 MiB | 4,18 MiB | Busca rápida de texto em código e documentos. |
| `fzf` | extra | `0.75.0-1` | 1,91 MiB | 5,50 MiB | Filtro interativo no terminal (também usado no rollback). |
| `zoxide` | extra | `0.10.0-1` | 449,76 KiB | 1,12 MiB | Navegação rápida de diretórios. |
| `yazi` | extra | `26.9.1-2` | 9,30 MiB | 34,14 MiB | Gerenciador de arquivos no terminal. |
| `poppler` | extra | `26.11.0-1` | 1,84 MiB | 6,86 MiB | `pdftotext` e utilitários PDF. |
| `tesseract` | extra | `5.5.5-1` | 1,74 MiB | 4,82 MiB | OCR sob demanda. |
| `tesseract-data-por` | extra | `2:4.1.0-5` | 5,67 MiB | 14,63 MiB | Idioma português para OCR. |
| `perl-image-exiftool` | extra | `13.55-1` | 4,58 MiB | 18,06 MiB | Leitura e inspeção de metadados (`exiftool`) para triagem de mídia. |

## 9. Utilitários, backup, AppImage, automação, Tailscale e HD secundário

| Pacote | Repo | Versão checada | Download | Instalado | Por que entra |
|---|---|---|---:|---:|---|
| `git` | extra | `2.56.1-1` | 7,40 MiB | 33,54 MiB | Versionamento de `~/sistema/`, `~/agente/` e projetos. |
| `python` | core | `3.14.10-1` | 13,60 MiB | 74,02 MiB | Executa a ponte local `agyos-mcp-bridge` (`127.0.0.1`) sem dependências externas. |
| `restic` | extra | `0.20.0-1` | 12,25 MiB | 48,27 MiB | Backup incremental/cifrado para `/mnt/arquivo/backup-restic`. |
| `jq` | extra | `1.8.2-1` | 208,09 KiB | 480,87 KiB | Parse JSON seguro nos scripts (API do GitHub e `tailscale status --json`). |
| `curl` | core | `8.23.0-2` | 1,31 MiB | 2,26 MiB | Downloads, checagem do MCP e instalador oficial do `agy`. |
| `unzip` | extra | `6.0-23` | 141,28 KiB | 308,07 KiB | Descompactar `.zip` em `~/downloads/`. |
| `tar` | core | `1.35-5` | 765,26 KiB | 2,80 MiB | Arquivos `.tar.*`. |
| `fuse2` | extra | `2.9.9-6` | 120,48 KiB | 455,83 KiB | Suporte nativo a AppImages que ainda exigem `libfuse.so.2`. |
| `ydotool` | extra | `1.0.4-3` | 16,57 KiB | 44,10 KiB | Mãos (mouse/teclado sintético) em Wayland, restrito ao grupo `input` via udev. |
| `tailscale` | extra | `1.104.7-1` | 12,46 MiB | 51,76 MiB | Rede privada + `tailscale serve` (nunca Funnel) para o Mimo operar as pontes MCP. |
| `bash-completion` | extra | `2.18.0-1` | 224,86 KiB | 1018,78 KiB | Autocompletar de `pacman`, `nmcli`, `systemctl` e `git`. |
| `sudo` | core | `1.9.17.p2-7` | 1,86 MiB | 7,85 MiB | Regra restrita (`/etc/sudoers.d/agyos`) para `pacman` e `snapper`. |
| `nano` | core | `9.3-1` | 634,52 KiB | 2,84 MiB | Editor simples para emergência e ajustes manuais. |
| `less` | core | `1:710-1` | 168,79 KiB | 337,67 KiB | Paginador padrão (`man`, `git diff`, logs). |
| `htop` | extra | `3.5.3-1` | 180,00 KiB | 421,16 KiB | Monitor de CPU/RAM leve no terminal (único, sem `btop`). |
| `man-db` | core | `2.13.3-1` | 1,22 MiB | 2,52 MiB | Páginas de manual offline para o agente e usuário. |
| `ntfs-3g` | extra | `2026.9.28-1` | 63,26 KiB | 171,28 KiB | Fallback caso o HD de 500 GB use NTFS antigo (`ntfs3` já vem no kernel). |
| `exfatprogs` | extra | `1.4.5-1` | 116,77 KiB | 359,30 KiB | Suporte a exFAT em pendrives ou no HD secundário. |

> **Nota sobre `atk`:** no Arch atual não existe pacote separado `atk`; quem fornece `atk=2.62.2-1` é **`at-spi2-core`**. Por isso `pacotes-base.txt` lista `at-spi2-core` para não quebrar o `pacstrap`.

## Ferramentas instaladas no primeiro boot (fora do `core`/`extra`)

- **`antigravity-cli` (`agy`):** script oficial `https://antigravity.google/cli/install.sh` (valida SHA-512).
- **BrowserOS neo:** AppImage oficial (`browseros-ai/BrowserOS`), via `agyos-browser-update` (SHA-256 + rollback), MCP na porta **`9010`**.
- **Obscura (`v0.2.9`):** navegador headless em Rust (`h4ckf0r0day/obscura`, `obscura-x86_64-linux.tar.gz`, SHA-256), via `agyos-tools-setup --obscura`.
- **DeskDive (`v0.4.2`):** olhos via MCP (`lymvista/DeskDive`, `deskdive-x86_64-unknown-linux-gnu.tar.gz`, SHA-256), via `agyos-tools-setup --deskdive`. Em Wayland atua como captura; cliques e digitação ficam no `ydotool`.

## O que ficou fora da v1 (e por quê)

- **`pandoc-cli`:** fora por decisão. Puxa 241 pacotes Haskell/GHC (68,9 MiB de download, ~350–450 MiB instalados) e pesa no `pacman -Syu`. Instala-se sob demanda via `sudo pacman -S pandoc-cli` se um dia fizer falta.
- **`btop`:** redundante com `htop`.
- **`pipewire-jack`:** sem uso previsto de produção de áudio profissional.
- **`seatd`:** desnecessário com `systemd-logind`, que já gerencia sessão e GPU para o `labwc` via `libseat`.
- **`antigravity-cli` (`agy`):** não existe nos repos oficiais `core`/`extra` do Arch (neste PC veio do Omarchy). É instalado no primeiro boot como usuário comum pelo script oficial `https://antigravity.google/cli/install.sh` (valida SHA-512 e instala em `~/.local/bin/agy`).
- **BrowserOS neo:** AppImage oficial (`browseros-ai/BrowserOS`), baixado no primeiro boot pelo script `agyos-browser-update` (com SHA-256 e rollback local).

## Candidatos a enxugar depois do primeiro boot

1. **`linux-firmware` (economia potencial de ~220–270 MiB):** rode `lspci -k | grep -A3 -E 'Network|VGA'` no IdeaPad, identifique o fabricante real do Wi-Fi e troque o meta-pacote pelos submódulos exatos (`linux-firmware-intel` = 150,45 MiB + `linux-firmware-realtek` = 8,67 MiB **ou** `linux-firmware-atheros` = 55,57 MiB).
2. **`ttf-jetbrains-mono-nerd` (231,92 MiB):** se o disco ou o tempo de atualização incomodar, pode ser removido mantendo `ttf-dejavu` + `noto-fonts`.
3. **`noto-fonts` (106,82 MiB):** dá para trocar por fontes ainda menores se não precisar de scripts internacionais amplos no navegador.
