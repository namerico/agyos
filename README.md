# AgyOS

![Papel de parede do AgyOS na tela do notebook Lenovo IdeaPad, com o símbolo orbital azul-violeta e o nome AgyOS centralizados](assets/wallpaper-agyos.jpg)

Um Linux enxuto feito para rodar com o agente no centro, não com inteligência artificial pendurada por cima de um desktop comum.

**Vídeo do sistema funcionando:** [youtube.com/shorts/HLRsH4M5rHo](https://youtube.com/shorts/HLRsH4M5rHo)

---

## O que é e por que existe

Quase toda tentativa de "Linux com IA" pega uma distro inteira, cheia de aplicativo de escritório, barra cheia de plugin e daemon rodando em segundo plano, e joga um chat por cima. Em máquina forte isso passa despercebido. Num notebook antigo de 4 GB de RAM, o sistema come a memória antes mesmo de você abrir o trabalho.

O AgyOS inverte essa lógica. O notebook liga, pede senha em texto e abre direto o terminal com o **Antigravity CLI (`agy`)**. É ele quem comanda a máquina: instala pacotes, checa o tamanho antes, consulta rede e áudio, tira snapshot, edita configurações, atualiza o navegador e registra cada passo no Git. Parte gráfica só existe quando a tarefa precisa de olhos ou mãos — basicamente para o **BrowserOS neo**.

Ideia minha (**Nélio**), desenhada e construída em parceria entre o **Mimo (Muse)** e o **Antigravity**. Não é uma distro do zero nem uma ISO pública pronta: é um kit pessoal e reproduzível em cima do Arch Linux oficial, pensado para evoluir pelo uso real. Entra o que faz falta. Sai o que pesa.

---

## Estado atual da instalação

Ainda não existe uma ISO do AgyOS. O projeto está bem no começo.

A primeira instalação foi feita na mão, direto num notebook real. Quando o `install.sh` parou na etapa de senha, precisei concluir a configuração com recuperação manual para o sistema subir. Funcionou — e está rodando —, mas ainda não é "clicar em avançar".

Hoje, quem quiser testar precisa seguir o roteiro manual deste kit a partir de um pendrive do Arch, o que pede algum conhecimento técnico (UEFI, particionamento, `iwctl`, terminal). O caminho a partir daqui é simples: primeiro corrigir o instalador, depois testar uma instalação limpa numa máquina virtual e, só quando isso passar sem susto, gerar uma ISO bootável com instalador guiado para qualquer pessoa gravar no pendrive e instalar.

---

## O hardware real onde ele roda

- **Notebook:** Lenovo IdeaPad 320-14IKB
- **CPU / GPU:** Intel Core i3-6006U (2 núcleos, 4 threads, 2,0 GHz) + Intel HD Graphics 520
- **RAM:** 4 GB DDR4 soldados (há 1 slot livre, mas o projeto inteiro foi pensado para os 4 GB atuais)
- **SSD:** 128 GB (sistema, Btrfs com compressão `zstd:3`)
- **HD secundário:** 500 GB em `/mnt/arquivo` (arquivo morto, mídia e backup `restic` — nunca formatado pelo instalador, montado com `nofail`)
- **Tela / teclado / rede:** 14" `1366×768`, ABNT2, Wi-Fi 802.11ac, Bluetooth 4.1
- **Detalhe da vida real:** a bateria não segura mais carga, o notebook roda direto na tomada.

---

## Como foi feito

1. **Planejamento e arquitetura (Mimo + Antigravity):** fechamos as regras, a lista enxuta de **61 pacotes** (todos de `core`/`extra` do Arch, sem `pandoc-cli`, sem `btop`, sem `pipewire-jack`, sem `seatd`), a constituição do agente em `AGENTS.md`, o `sudoers` limitado e o roteiro de instalação.
2. **Kit reproduzível:** montamos o `install.sh` (com trava dupla antes de apagar o SSD e cópia automática do kit para `/root/agyos-kit` antes de mexer em `/mnt`), as configs prontas, os scripts operacionais e a validação de sintaxe (`bash -n`, `visudo -cf`, `foot --check-config`, `tomllib`, `xml.etree.ElementTree`).
3. **Pendrive único:** gravamos um pendrive Ventoy (GPT/UEFI) com a ISO oficial do Arch Linux (`2026.12.01`, SHA256 validado) e a pasta `agyos/` completa na raiz da partição de dados.
4. **Instalação real (22/12/2026):** o sistema subiu no IdeaPad a partir do kit. Durante a instalação, o `install.sh` parou na etapa de senha — foi feita **recuperação manual** para concluir a configuração e subir o sistema. Desde **22/12/2026**, o AgyOS está instalado e rodando no notebook.

---

## Como funciona hoje

- **Boot e disco:** `systemd-boot`, kernel `linux` padrão, Btrfs com subvolumes `@`, `@home` e `@snapshots` (`compress=zstd:3`), swap em `zram` (`zstd`, sem partição de swap).
- **Login e sessão:** `greetd` + `tuigreet` em texto com senha (sem autologin e sem LUKS). Depois do login, o `labwc` abre o `foot` em tela cheia rodando `agyos-session`, que sobe o `agy` em `~/agente` com `--mode accept-edits --add-dir ~/sistema`. Se o `agy` sair ou travar, o terminal devolve um `bash` comum automaticamente.
- **Saída de emergência:** `Ctrl+Alt+Enter` abre outro `bash` separado a qualquer hora; `Ctrl+Alt+F2` abre um TTY puro. O notebook nunca fica refém do agente.
- **Navegador único:** **BrowserOS neo** via AppImage oficial, sob demanda (com validação SHA-256 e versão anterior guardada para rollback). No notebook em uso, o `agy` comanda o navegador via **MCP na porta `9010`**.
- **Autonomia com trava:** `sudo` sem senha **apenas** para `/usr/bin/pacman` e `/usr/bin/snapper`, com log em `/var/log/sudo-agyos.log`. Todo o resto pede senha no terminal. Regra de ouro na constituição do `agy`: instala e adapta com snapshot e registro; **sempre pede confirmação antes de apagar, enviar ou pagar**. Senhas e tokens nunca passam pelo agente.
- **Rede, áudio e busca:** NetworkManager via `nmcli` (sem applet), PipeWire + WirePlumber, `fd`, `ripgrep`, `fzf`, `zoxide`, `yazi`, `pdftotext` (`poppler`), `tesseract` (`por`), `exiftool`, `git` e `restic`.
- **Evolução e histórico:** mudanças de sistema ficam em `~/agente/changelog.md`, `~/agente/memoria.md`, snapshots do **Snapper** (`snap-pac` dispara `pre`/`post` no `pacman`) e **Git em `~/sistema/`**.

### Pastas do usuário no AgyOS

- `~/agente/` — `AGENTS.md`, memória, changelog, medições e logs
- `~/sistema/` — cópia do kit, lista de pacotes e configs versionadas em Git
- `~/projetos/` — código e projetos ativos
- `~/documentos/` — textos, PDFs e notas
- `~/imagens/` — `capturas/`, fotos e imagens geradas
- `~/downloads/` — caixa de entrada que o `agy` tria e move pro lugar certo
- `~/videos/` — só o que está em uso
- `/mnt/arquivo/` — HD de 500 GB (arquivo morto e backups `restic`)

---

## Estrutura deste repositório

```text
agyos/
├── install.sh                 # Instalador para a ISO live do Arch (trava dupla no SSD)
├── packages/
│   ├── pacotes-base.txt       # 61 pacotes core/extra consumidos pelo pacstrap
│   └── pacotes.md             # Justificativa, repo, versão e tamanho de cada pacote
├── configs/
│   ├── boot/                  # loader.conf e template da entrada systemd-boot
│   ├── etc/                   # greetd, zram, journald, sudoers, snapper, locale, vconsole, NetworkManager
│   └── home/                  # labwc, foot, fuzzel, mako, .bash_profile e .bashrc
├── scripts/
│   ├── agyos-session          # Sobe o agy (--mode accept-edits) e cai em bash se sair
│   ├── agyos-browser          # Abre/checa BrowserOS neo sob demanda e registra o MCP
│   ├── agyos-browser-update   # Atualiza AppImage via GitHub com SHA-256 e rollback
│   ├── agyos-rollback         # Desfaz mudanças via Snapper no terminal
│   ├── agyos-backup           # Backup incremental restic para /mnt/arquivo
│   └── agyos-medir            # Coleta RAM, disco e tempo de boot
├── agente/
│   ├── AGENTS.md              # Constituição do agy (limites, logs, triagem, medição)
│   ├── memoria.md             # Template de memória operacional do hardware
│   └── changelog.md           # Template de registro de mudanças
└── docs/
    ├── roteiro-instalacao.md  # Passo a passo de instalação com pendrive único (Ventoy)
    └── plano-medicao.md       # Metas (< 800 MB RAM, < 12 GB disco) e rotina de coleta
```

*(O vídeo de tela, o vídeo editado e fotos locais ficam fora do repositório de propósito para mantê-lo leve. O vídeo final está no YouTube: [youtube.com/shorts/HLRsH4M5rHo](https://youtube.com/shorts/HLRsH4M5rHo).)*

---

## Como instalar a partir do kit

1. Coloque a ISO oficial do Arch Linux e esta pasta `agyos/` num pendrive com **Ventoy** (GPT/UEFI).
2. No IdeaPad, confira na BIOS: **Boot Mode: UEFI** e **Secure Boot: Disabled**.
3. Dê boot pelo pendrive, escolha a ISO do Arch, ajuste o teclado (`loadkeys br-abnt2`) e conecte o Wi-Fi (`iwctl`).
4. Monte a partição de dados do Ventoy em **`/root/kit`** (fora de `/mnt`, para não colidir com o particionamento) e rode o script:
   ```bash
   mkdir -p /root/kit
   mount /dev/disk/by-label/Ventoy /root/kit
   cd /root/kit/agyos
   bash install.sh
   ```
5. Confirme as duas travas do SSD de 128 GB (nunca o HD de 500 GB), defina as senhas de `root` e usuário, e reinicie retirando o pendrive.
6. No primeiro boot, como usuário comum, instale o `agy` pelo script oficial da Google (`https://antigravity.google/cli/install.sh`), faça `agy login`, rode `agyos-browser-update` e conecte o MCP.

O passo a passo completo, incluindo os testes de boot, rede, sudo e rollback, está em [docs/roteiro-instalacao.md](docs/roteiro-instalacao.md).

---

## O que já foi provado no notebook real

- Sistema instalado e em uso no IdeaPad 320-14IKB desde **22/12/2026**.
- `agy` operando direto no terminal (`accept edits`): mede pacotes com `pacman -Si`, pergunta antes de escolher ferramentas, instala e registra tudo (`Snapshot #12`, `commit 23a05b5` e `memoria.md` visíveis no uso real).
- Aceleração de vídeo **Intel VA-API** funcionando na HD 520 (`wf-recorder 0.6.0` gravando em H.264 com script `~/.local/bin/agyos-gravar`).
- **BrowserOS neo** abrindo pelo `fuzzel` e conectado ao Antigravity (`1 agent connected`, `23.5K AI tokens saved · 60% fewer`, tarefas reais em `drive.google.com` e `muse.ai`).
- Estrutura de pastas mínimas no `yazi` (`agente`, `documentos`, `downloads`, `imagens`, `projetos`, `sistema`, `videos`) e evolução real pelo uso (barra superior mínima adicionada, `mpv`, `Geany`, `micro` e `gh` instalados conforme surgiu necessidade).

## O que ainda falta medir ou testar

- **Rodar `agyos-medir --save`** com tudo fechado (depois da barra e dos extras que entraram) para registrar a linha de base oficial de RAM em repouso (meta `< 800 MB`), disco (meta `< 12 GB`) e tempo de boot.
- **Enxugar `linux-firmware`:** conferir o chipset Wi-Fi exato com `lspci -k` e trocar o meta-pacote só pelos módulos necessários (~220–270 MB de economia).
- **Alinhar a porta MCP nos arquivos do kit:** o notebook real hoje opera o BrowserOS neo na porta **`9010`**, mas `scripts/agyos-browser`, `agente/AGENTS.md` e `agente/memoria.md` neste kit inicial ainda citam `9200`.
- **Ajustes da barra superior:** travar o teto do volume (no vídeo o alto-falante apareceu em `130%` por boost de software) e remover o ícone de bateria se ela continuar rodando só na tomada.
- **Testar em carga o `agyos-backup`** (`restic` para `/mnt/arquivo`) e rodar **`shellcheck`** nos scripts (pendente por não estar instalado na máquina de criação).
- **Corrigir a etapa de senha do `install.sh`:** investigar o que parou na instalação real para a próxima reinstalação sair 100% sem intervenção manual.

---

## Conclusão

Hardware antigo só parece morto quando o sistema operacional resolve fazer tudo por você — e cobra 2 GB de RAM só para ligar a tela. Quando você entrega o comando para um agente enxuto, deixa o gráfico só para o que exige navegador e protege cada mudança com snapshot e Git, até um IdeaPad de 4 GB volta a render trabalho de verdade.
