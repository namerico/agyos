# AgyOS

![Papel de parede do AgyOS na tela do notebook Lenovo IdeaPad, com o símbolo orbital azul-violeta e o nome AgyOS centralizados](assets/wallpaper-agyos.jpg)

Um Linux enxuto feito para rodar com o agente no centro, não com inteligência artificial pendurada por cima de um desktop comum.

**Vídeos do sistema funcionando:**
- Apresentação curta (Short): [youtube.com/shorts/HLRsH4M5rHo](https://youtube.com/shorts/HLRsH4M5rHo)
- Mimo operando o AgyOS pela rede privada (16:9): [youtu.be/OBPZyaiuaNs](https://youtu.be/OBPZyaiuaNs)

---

## O que é e por que existe

Quase toda tentativa de "Linux com IA" pega uma distro inteira, cheia de aplicativo de escritório, loja de apps e serviço sobrando em segundo plano, e joga um chat por cima. Em máquina forte isso passa. Num notebook antigo de 4 GB de RAM, o sistema devora a memória antes mesmo de você abrir o navegador.

O AgyOS vira essa chave. O computador liga, mostra uma tela de login gráfica limpa com letras grandes e a logo do AgyOS, e abre direto o terminal com o **Antigravity CLI (`agy`)**. Ele mede o pacote antes de instalar, cuida da rede e do áudio, tira snapshot, atualiza o navegador e registra cada mudança no Git. Gráfico só entra quando a tarefa pede olhos, mãos ou navegador.

Ideia minha (**Nélio**), desenhada e evoluída em parceria entre o **Mimo (Muse)** e o **Antigravity**, em cima do Arch Linux oficial. Entra o que faz falta. Sai o que pesa.

---

## Estado atual: ISO pronta e validada em VM

A **ISO bootável UEFI do AgyOS** agora existe, é **100% limpa e genérica** (nada do meu computador, nenhum dado pessoal, nenhuma conta, nenhum cache) e foi testada de ponta a ponta numa **máquina virtual QEMU/KVM + OVMF/UEFI com 4 GB de RAM**.

No caminho, a VM pegou oito bugs reais que já foram corrigidos neste repositório:
1. O `install.sh` saía em silêncio ao apertar Enter no fuso horário por causa de `[ -n ... ] && ...` sob `set -e`. O mesmo padrão apareceu e foi corrigido em `agyos-browser-update`, `agyos-rollback`, `agyos-medir` e `agyos-tools-setup`.
2. O `arch-chroot` monta um `tmpfs` em `/mnt/tmp` e escondia `/tmp/agyos-chroot.sh` e `/tmp/agyos-kit`. Agora ambos ficam em `/mnt/root/.agyos-*`.
3. Faltava `sync` no encerramento do `install.sh`, o que podia deixar arquivos baixados no chroot com 0 byte numa desmontagem apressada.
4. `agyos-tools-setup` sobrescrevia a variável de modo quando duas flags vinham juntas (ex.: `--deskdive --officecli`).
5. `agyos-medir` imprimia `indisponivel` no fim do `blame` por SIGPIPE de `head -n 10` sob `pipefail`.
6. O `cage` não implementa `wlr-layer-shell`, então `gtkgreet -l` + `swaybg` derrubava o login no boot. Agora o `gtkgreet` roda direto no `cage` com fundo escalado em CSS (`background-size: cover`), barra de título escura limpa e `/etc/greetd/environments` sem comentário `#`.
7. O BrowserOS neo pedia `$DISPLAY` mesmo com `--ozone-platform-hint=auto`. Passar `--ozone-platform=wayland --enable-features=UseOzonePlatform` abriu em Wayland puro sem faltar nenhuma biblioteca.
8. O próprio BrowserOS neo abre as portas `9010` e `9011`, então movi a ponte local `agyos-mcp-bridge` para **`127.0.0.1:9021`**.

**Números medidos na VM (4 GB RAM, disco virtual 32 GB):**
- **RAM em repouso** (`labwc` + `waybar` + `mako` + `foot` + `agy` abertos, sem navegador): **665 MiB / 3900 MiB** (meta: `< 800 MB`).
- **RAM com BrowserOS neo aberto** (primeira janela): **966 MiB / 3900 MiB** (no IdeaPad real, com abas e uso contínuo, mediu **2066 MiB**).
- **Sistema instalado em `/`** (com `agy`, BrowserOS neo, Obscura, DeskDive e OfficeCLI): **3,54–3,59 GiB** (meta: `< 12 GB`; no IdeaPad real com uso diário: **10,05 GiB**).
- **Boot (`systemd-analyze`):** **6,070 s** (`751 ms` kernel + `1,388 s` initrd + `3,930 s` userspace; no IdeaPad real: **14,2 s**).
- **Pacotes na instalação limpa:** **508** no total / **79** explícitos (antes de incluir `xdg-utils`, que soma mais `310 KiB` e leva `pacotes-base.txt` para **80**).

> **Aviso de segurança honesta:** nos testes da VM, o próprio binário do BrowserOS neo escutou em `0.0.0.0:9010` e `0.0.0.0:9011`. Em rede doméstica controlada isso passa, mas em Wi-Fi público vale fechar com `nftables` (ainda pendente no kit). A ponte `agyos-mcp-bridge`, essa sim, escuta só em `127.0.0.1:9021` e recusa qualquer `Host` fora da tailnet (`403`).

---

## O hardware real onde ele nasceu

- **Notebook:** Lenovo IdeaPad 320-14IKB
- **CPU / GPU:** Intel Core i3-6006U (2 núcleos, 4 threads, 2,0 GHz) + Intel HD Graphics 520
- **RAM:** 4 GB DDR4 soldados (1 slot livre, mas todo o projeto mira os 4 GB atuais)
- **SSD:** 128 GB (sistema, Btrfs com compressão `zstd:3`)
- **HD secundário:** 500 GB em `/mnt/arquivo` (arquivo morto, mídia e backup `restic` — nunca formatado, montado com `nofail`)
- **Tela / teclado / rede:** 14" `1366×768`, ABNT2, Wi-Fi 802.11ac, Bluetooth 4.1
- **Vida real:** a bateria só segura na tomada, e o microfone interno vem com os canais L/R em fase invertida (180°) — resolvido com filtro mono parametrizado (`agyos-mic-fix`).

---

## Como funciona hoje

- **Boot e disco:** `systemd-boot`, kernel `linux` padrão, Btrfs (`@`, `@home`, `@snapshots`, `compress=zstd:3`), swap em `zram` (`zstd`, sem partição de swap).
- **Login e sessão:** `greetd` + `cage` + **`ReGreet`** (`greetd-regreet`) com a logo do AgyOS ao fundo, campos grandes em **22 px** e **lembrança do último usuário** (depois do primeiro boot basta digitar a senha; sem autologin e sem LUKS). Depois do login, o `labwc` sobe a barra enxuta `waybar` (rede, volume travado em 100%, RAM — sem ícone de bateria para máquinas de tomada) e o `foot` maximizado com `agyos-session`, rodando `agy --mode accept-edits --add-dir ~/sistema` em `~/agente`. Se o `agy` sair ou travar, o terminal devolve um `bash` comum.
- **Menu de aplicativos (`fuzzel`):** clicar no logo `AgyOS` na `waybar` (ou apertar `Super+Space`/`Alt+Space`) chama `agyos-menu`, que faz **toggle** (abre/fecha) sem empilhar menus. `Esc` fecha. *(Limitação conhecida no `labwc`: clicar fora do menu pode não fechar dependendo do foco de `layer-shell` — clicar no logo de novo ou `Esc` fecha de forma confiável.)*
- **Saída de emergência:** `Ctrl+Alt+Enter` abre um `bash` separado; `Ctrl+Alt+F2` abre um TTY puro; `Super+L` bloqueia com `swaylock`.
- **Navegador único e documentos:** **BrowserOS neo** via AppImage oficial, sob demanda (SHA-256 + rollback), **MCP na porta `9010`**, abrindo em Wayland puro. `agyos-browser-update` varre as 100 releases mais recentes do repositório (evitando falhar quando a `latest` é uma extensão). Para documentos `.docx`/`.xlsx`/`.pptx`, `agyos-browser --open` gera uma prévia HTML local via `officecli view <arquivo> html` e abre no BrowserOS neo (`.pdf` e `.html` vão direto como `file:///`). Pastas XDG ficam padronizadas em minúsculo via `~/.config/user-dirs.dirs` e download do BrowserOS apontado para `~/downloads` (sem criar `~/Downloads`).
  - *Achado real sobre `browseros-claw-server`:* o binário embutido no AppImage do BrowserOS neo dispara **`SIGILL` (`trap invalid opcode`)** em CPUs sem **AVX2** (como mini PCs Celeron ou VMs QEMU `-cpu host` em cima de Celeron — no i3-6006U Skylake real há AVX2). Não é biblioteca faltando (`ldd` limpo). O `agyos-browser` avisa quando a CPU não tem AVX2 e roda com `ulimit -c 0` para não encher o SSD/journal com coredumps em loop.
- **Base funcional baixada limpa com hash (no instalador ou 1º boot):**
  - **`agy`** (`https://antigravity.google/cli/install.sh`, SHA-512)
  - **BrowserOS neo** (`browseros-ai/BrowserOS`, SHA-256, porta MCP `9010`)
  - **Obscura** (`h4ckf0r0day/obscura`, SHA-256): navegador headless leve em Rust
  - **DeskDive** (`lymvista/DeskDive`, SHA-256): olhos via MCP
  - **OfficeCLI** (`iOfficeAI/OfficeCLI`, SHA-256): `.docx`/`.xlsx`/`.pptx` via terminal
- **Mãos e pontes privadas:** `ydotool` via `/dev/uinput` restrito ao grupo `input` (`0660`, nunca `0666`). `agyos-mcp-bridge` escuta exclusivamente em `127.0.0.1:9021`, valida o header `Host` exato da tailnet e `agyos-tailscale-setup` publica apenas com `tailscale serve` (nunca `funnel`).
- **Sob demanda (`packages/pacotes-sob-demanda.txt`):** `tesseract`/`tesseract-data-por`, `whisper-cpp`/`wtype`, `wf-recorder`, `rclone`, `uv`, `github-cli`, `yt-dlp` e `pandoc-cli` via `agyos-extras`.
- **Autonomia com trava:** `sudo` sem senha apenas para `/usr/bin/pacman` e `/usr/bin/snapper`, com log em `/var/log/sudo-agyos.log`. A constituição em `AGENTS.md` libera instalar e adaptar com snapshot e Git, mas exige confirmação antes de **apagar, enviar ou pagar**.

---

## Estrutura do repositório

```text
agyos/
├── install.sh                 # Instalador guiado genérico (--resume, /dev/tty, sync, trava dupla)
├── archiso/
│   ├── profiledef.sh          # Perfil UEFI enxuto (zstd, systemd-boot)
│   ├── packages.x86_64        # 34 pacotes base do ambiente live
│   ├── build-iso.sh           # Prepara /opt/agyos-kit limpo, varre segredos e roda mkarchiso
│   ├── efiboot/               # Entrada UEFI do instalador live
│   └── airootfs/              # vconsole ABNT2, motd e launcher em tty1 (só no live)
├── packages/
│   ├── pacotes-base.txt       # 80 pacotes core/extra consumidos pelo pacstrap
│   ├── pacotes-sob-demanda.txt# Extras instalados via agyos-extras
│   └── pacotes.md             # Reconciliação das 4 listas (base, hash, sob demanda, nunca entra)
├── configs/
│   ├── boot/                  # loader.conf e template da entrada systemd-boot
│   ├── etc/                   # greetd (gtkgreet + agyos-login.jpg), zram, sudoers.template, snapper.template, udev, pipewire, NM
│   └── home/                  # labwc, foot, fuzzel, mako, waybar, swaylock, mimeapps, ydotoold, bash
├── scripts/
│   ├── agyos-session          # Sobe o agy (--mode accept-edits) e cai em bash se sair
│   ├── agyos-browser          # Abre BrowserOS neo em Wayland, prévia Office via officecli, ulimit -c 0 e MCP 9010
│   ├── agyos-browser-update   # Varre releases recentes, baixa AppImage com SHA-256 da mesma release e rollback
│   ├── agyos-menu             # Toggle do fuzzel (evita menus empilhados)
│   ├── agyos-tools-setup      # Instalação guiada (SHA-256) de Obscura, DeskDive e OfficeCLI
│   ├── agyos-extras           # Lista/instala pacotes sob demanda
│   ├── agyos-mcp-bridge       # Ponte HTTP local (127.0.0.1:9021) com validação de Host da tailnet
│   ├── agyos-tailscale-setup  # Login guiado e tailscale serve (nunca Funnel)
│   ├── agyos-mic-fix          # Ativa/reverte correção de fase (180°) do microfone interno
│   ├── agyos-rollback         # Desfaz mudanças via Snapper no terminal
│   ├── agyos-backup           # Backup incremental restic para /mnt/arquivo
│   └── agyos-medir            # Coleta RAM, disco e tempo de boot
├── agente/
│   ├── AGENTS.md              # Constituição do agy
│   ├── memoria.md             # Memória genérica do ambiente
│   └── changelog.md           # Registro de mudanças
├── assets/
│   └── wallpaper-agyos.jpg    # Papel de parede com a logo do AgyOS
└── docs/
    ├── roteiro-instalacao.md  # Como gravar a ISO (Ventoy ou dd), instalar e validar
    └── plano-medicao.md       # Metas, números da VM e comparação com o IdeaPad real
```

---

## Como gerar a ISO, gravar no pendrive e instalar

**Gerar a ISO a partir deste repositório (em um Arch Linux com `archiso`):**
```bash
sudo bash archiso/build-iso.sh /caminho/work /caminho/out
```
O script limpa e copia apenas o kit genérico para `/opt/agyos-kit`, barra qualquer vazamento de dados pessoais ou segredos, roda o `mkarchiso` e gera `agyos-YYYY.MM.DD-x86_64.iso` junto com `.sha256` (ficou em **1002 MiB** na build de 24/12/2026).

**Gravar no pendrive:**
- **Ventoy (recomendado):** copie o `.iso` para a partição de dados do Ventoy (GPT/UEFI).
- **`dd` direto** (apaga o pendrive inteiro — confira o `/dev/sdX` com `lsblk`):
  ```bash
  sudo dd bs=4M if=agyos-YYYY.MM.DD-x86_64.iso of=/dev/sdX conv=fsync status=progress
  ```

Passo a passo completo de BIOS, Wi-Fi, retomada e primeiro boot em [docs/roteiro-instalacao.md](docs/roteiro-instalacao.md).

---

## Pendências honestas antes do uso amplo

- Gravar a ISO reconstruída em um pendrive real e fazer uma instalação limpa em hardware físico (Wi-Fi real, áudio/microfone real e `lspci -k` para enxugar `linux-firmware`).
- Avaliar regra simples de `nftables` para impedir que o BrowserOS neo exponha `9010`/`9011` na rede local fora de `127.0.0.1`.
- Testar `agyos-backup` em carga real no HD secundário de 500 GB.
- Validar login real (`agy login` e `tailscale up` + `tailscale serve`) — propositalmente fora do teste automático da VM para nenhuma credencial pessoal tocar a imagem.

---

## Conclusão

Hardware simples não morre quando você tira o peso morto da frente. Provar a instalação inteira numa VM com 4 GB de RAM — pegando bug de `set -e`, `arch-chroot`, `cage` e Wayland antes de encostar num disco de verdade — transforma o AgyOS de experimento de um notebook só numa ISO limpa que qualquer pessoa pode gravar no pendrive, subir e adaptar ao próprio uso.
