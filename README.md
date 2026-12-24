# AgyOS

![Papel de parede do AgyOS na tela do notebook Lenovo IdeaPad, com o símbolo orbital azul-violeta e o nome AgyOS centralizados](assets/wallpaper-agyos.jpg)

Um Linux enxuto feito para rodar com o agente no centro, não com inteligência artificial pendurada por cima de um desktop comum.

**Vídeo do sistema funcionando:** [youtube.com/shorts/HLRsH4M5rHo](https://youtube.com/shorts/HLRsH4M5rHo)

---

## O que é e por que existe

Quase toda tentativa de "Linux com IA" pega uma distro inteira, cheia de aplicativo de escritório, barra cheia de plugin e serviço sobrando em segundo plano, e joga um chat por cima. Em máquina forte isso passa. Num notebook antigo de 4 GB de RAM, o sistema come a memória antes mesmo de você começar.

O AgyOS vira essa chave. O notebook liga, pede senha em texto e abre direto o terminal com o **Antigravity CLI (`agy`)**. Ele mede o pacote antes de instalar, cuida da rede e do áudio, tira snapshot, atualiza o navegador e registra cada passo no Git. Gráfico só entra quando a tarefa precisa de olhos, mãos ou navegador.

Ideia minha (**Nélio**), desenhada e evoluída em parceria entre o **Mimo (Muse)** e o **Antigravity**, em cima do Arch Linux oficial. Entra o que faz falta. Sai o que pesa.

---

## Estado atual da instalação

Ainda não existe uma ISO do AgyOS. O projeto está no começo, mas o kit já deu um salto depois da primeira instalação real no notebook.

Naquela primeira tentativa, em **22/12/2026**, o `install.sh` particionou o SSD, instalou os pacotes e **parou na etapa da senha do `root`** sem eu digitar nada — precisei terminar na mão para o sistema subir. A causa foi encontrada e corrigida: o bloco do `arch-chroot` rodava via heredoc (`<<'CHROOT'`), ocupando o `stdin` que o `passwd` precisava ler do teclado. Agora o script roda a partir de um arquivo temporário, lê explicitamente de `/dev/tty`, repete o pedido até as senhas coincidirem e tem **modo de retomada (`--resume`)** para nunca reparticionar nem apagar o que já foi instalado.

Hoje quem quiser testar ainda segue o roteiro manual a partir de um pendrive do Arch, o que pede familiaridade com UEFI, `iwctl` e terminal. O próximo passo é rodar uma instalação limpa numa máquina virtual (QEMU/KVM), validar tudo de ponta a ponta e só depois empacotar uma ISO bootável com instalador guiado.

---

## O hardware real onde ele roda

- **Notebook:** Lenovo IdeaPad 320-14IKB
- **CPU / GPU:** Intel Core i3-6006U (2 núcleos, 4 threads, 2,0 GHz) + Intel HD Graphics 520
- **RAM:** 4 GB DDR4 soldados (1 slot livre, mas todo o projeto mira os 4 GB atuais)
- **SSD:** 128 GB (sistema, Btrfs com compressão `zstd:3`)
- **HD secundário:** 500 GB em `/mnt/arquivo` (arquivo morto, mídia e backup `restic` — nunca formatado, montado com `nofail`)
- **Tela / teclado / rede:** 14" `1366×768`, ABNT2, Wi-Fi 802.11ac, Bluetooth 4.1
- **Vida real:** a bateria só segura na tomada, e o microfone interno vem com os canais L/R em fase invertida (180°) — resolvido com filtro mono no PipeWire (`agyos-mic-fix`).

---

## Como funciona hoje

- **Boot e disco:** `systemd-boot`, kernel `linux` padrão, Btrfs (`@`, `@home`, `@snapshots`, `compress=zstd:3`), swap em `zram` (`zstd`, sem partição de swap).
- **Login e sessão:** `greetd` + `tuigreet` em texto com senha (sem autologin e sem LUKS). Depois do login, o `labwc` abre o `foot` em tela cheia com `agyos-session`, rodando `agy --mode accept-edits --add-dir ~/sistema` em `~/agente`. Se o `agy` sair ou travar, o terminal devolve um `bash` comum.
- **Saída de emergência:** `Ctrl+Alt+Enter` abre um `bash` separado; `Ctrl+Alt+F2` abre um TTY puro.
- **Navegador único e dependências completas:** **BrowserOS neo** via AppImage oficial, sob demanda (SHA-256 + rollback), **MCP na porta `9010`**. A lista de pacotes agora já inclui as dependências gráficas que faltaram na prática: `at-spi2-core` (fornece `atk` no Arch atual), `gtk3`, `nss`, `alsa-lib` e `libxkbcommon`.
- **Olhos, mãos e navegador invisível:**
  - **Obscura** (`h4ckf0r0day/obscura`): navegador headless leve em Rust para tarefas sem janela.
  - **DeskDive** (`lymvista/DeskDive`): olhos via MCP (em Wayland, captura de tela).
  - **ydotool**: mãos via `/dev/uinput`, restrito ao grupo `input` por regra `udev` (`0660`, nunca `0666`).
- **Pontes privadas para o Mimo:** `agyos-mcp-bridge` escuta **só em `127.0.0.1`** e valida o header `Host` contra o FQDN exato da tailnet. A publicação usa **somente `tailscale serve`** (nunca `tailscale funnel`). Login na Tailscale e ativação das pontes ficam numa etapa guiada no primeiro boot (`agyos-tailscale-setup`).
- **Autonomia com trava:** `sudo` sem senha apenas para `/usr/bin/pacman` e `/usr/bin/snapper`, com log em `/var/log/sudo-agyos.log`. Todo o resto pede senha. A constituição em `AGENTS.md` libera instalar e adaptar com snapshot e Git, mas trava confirmação antes de **apagar, enviar ou pagar**.

---

## Estrutura do repositório

```text
agyos/
├── install.sh                 # Instalador com retomada (--resume), senha em /dev/tty e trava dupla
├── packages/
│   ├── pacotes-base.txt       # 69 pacotes core/extra consumidos pelo pacstrap
│   └── pacotes.md             # Justificativa, repo, versão e tamanho de cada pacote
├── configs/
│   ├── boot/                  # loader.conf e template da entrada systemd-boot
│   ├── etc/                   # greetd, zram, journald, sudoers, snapper, udev (ydotool), pipewire (mic), NM
│   └── home/                  # labwc, foot, fuzzel, mako, systemd/user/ydotoold.service, bash
├── scripts/
│   ├── agyos-session          # Sobe o agy (--mode accept-edits) e cai em bash se sair
│   ├── agyos-browser          # Abre/checa BrowserOS neo e registra o MCP na porta 9010
│   ├── agyos-browser-update   # Atualiza AppImage via GitHub com SHA-256 e rollback
│   ├── agyos-tools-setup      # Instalação guiada (SHA-256) do Obscura e DeskDive
│   ├── agyos-mcp-bridge       # Ponte HTTP local (127.0.0.1) com validação de Host da tailnet
│   ├── agyos-tailscale-setup  # Login guiado e tailscale serve (nunca Funnel)
│   ├── agyos-mic-fix          # Ativa/reverte correção de fase (180°) do microfone interno
│   ├── agyos-rollback         # Desfaz mudanças via Snapper no terminal
│   ├── agyos-backup           # Backup incremental restic para /mnt/arquivo
│   └── agyos-medir            # Coleta RAM, disco e tempo de boot
├── agente/
│   ├── AGENTS.md              # Constituição do agy
│   ├── memoria.md             # Memória operacional do hardware
│   └── changelog.md           # Registro de mudanças
├── assets/
│   └── wallpaper-agyos.jpg    # Papel de parede com a logo do AgyOS
└── docs/
    ├── roteiro-instalacao.md  # Passo a passo completo (Ventoy, retomada e primeiro boot guiado)
    └── plano-medicao.md       # Metas (< 800 MB RAM, < 12 GB disco) e rotina de coleta
```

*(Vídeos e arquivos grandes ficam fora do repositório. O vídeo de apresentação está em [youtube.com/shorts/HLRsH4M5rHo](https://youtube.com/shorts/HLRsH4M5rHo).)*

---

## Como instalar a partir do kit

1. Coloque a ISO oficial do Arch Linux e esta pasta `agyos/` num pendrive com **Ventoy** (GPT/UEFI).
2. Na BIOS do notebook: **Boot Mode: UEFI** e **Secure Boot: Disabled**.
3. Dê boot pelo Arch, ajuste o teclado (`loadkeys br-abnt2`) e conecte o Wi-Fi (`iwctl`).
4. Monte a partição de dados do Ventoy em **`/root/kit`** (fora de `/mnt`) e rode:
   ```bash
   mkdir -p /root/kit
   mount /dev/disk/by-label/Ventoy /root/kit
   cd /root/kit/agyos
   bash install.sh
   ```
   Se precisar retomar depois de uma interrupção, rode `bash install.sh --resume` — nada já particionado ou instalado é apagado.
5. No primeiro boot, siga as etapas guiadas como usuário comum (`agy`, `agy login`, `agyos-browser-update`, `agyos-browser --setup-mcp`, e os opcionais `agyos-mic-fix --apply`, `agyos-tools-setup --all`, `agyos-tailscale-setup --login` / `--enable` e `ydotoold.service`).

Passo a passo completo em [docs/roteiro-instalacao.md](docs/roteiro-instalacao.md).

---

## O que já foi provado e o que ainda falta validar

**Já provado no IdeaPad real (desde 22/12/2026):**
- `agy` operando no terminal com `accept edits`, `pacman -Si`, perguntas interativas, `Snapshot #12` e `commit 23a05b5`.
- BrowserOS neo abrindo via `fuzzel` e conectado ao Antigravity (`1 agent connected`, `23.5K AI tokens saved · 60% fewer`).
- Aceleração Intel VA-API na HD 520 (`wf-recorder 0.6.0`), `yazi` com pastas em português, Obscura, DeskDive, `ydotool`, correção de fase do microfone e pontes privadas via Tailscale Serve.

**Ainda falta antes da ISO:**
- Testar esta nova versão do `install.sh` (com a correção de senha e `--resume`) numa **instalação limpa em máquina virtual** (QEMU/KVM com OVMF/UEFI).
- Rodar `agyos-medir --save` no notebook com barra e extras fechados para cravar a linha de base oficial (`< 800 MB` RAM, `< 12 GB` disco).
- Enxugar `linux-firmware` a partir do `lspci -k` real do notebook.
- Testar `agyos-backup` em carga real no HD de 500 GB.
- Validar a ponta a ponta do `agyos-mcp-bridge` + `tailscale serve` no fluxo real com o Mimo em um PC de trabalho limpo.

---

## Conclusão

Hardware simples não morre quando você tira o peso morto da frente. Colocar o agente direto no terminal, isolar a parte gráfica só para o que precisa dela, travar a rede remota só na Tailscale privada e exigir snapshot antes de cada mudança transforma um IdeaPad de 4 GB numa estação útil de verdade. Corrigir o instalador e provar o fluxo em máquina virtual é o passo que falta para transformar esse experimento pessoal numa ISO que qualquer pessoa consegue gravar e subir.
