# Roteiro de instalação — AgyOS (ISO UEFI)

Guia prático para gravar a ISO do AgyOS num pendrive, instalar do zero sem mexer em nenhum disco secundário e testar o sistema logo no primeiro boot.

---

## 1. Antes de começar

- A ISO é **online e enxuta** (~1 GiB): você precisa de cabo de rede ou Wi-Fi durante a instalação para o `pacstrap` baixar os pacotes oficiais do Arch.
- A ISO é **100% limpa e genérica**: ela pergunta nome de usuário, hostname (padrão `agyos`), fuso horário e senhas. Não vem conta pessoal nem arquivo de ninguém.
- Se o computador tiver um **HD secundário** com arquivos importantes, pode deixar conectado — o instalador nunca formata esse disco, só monta com `nofail` se você confirmar a partição.
- **Não tenha pressa na BIOS:** deixe **Boot Mode: UEFI** e **Secure Boot: Disabled**.

---

## 2. Gravar a ISO no pendrive

### Opção A — Ventoy (mais fácil)
1. Se o pendrive já usa Ventoy em GPT/UEFI, apenas copie `agyos-YYYY.MM.DD-x86_64.iso` para a partição de dados do Ventoy.
2. Rode `sync` e ejete com segurança.

### Opção B — `dd` direto (apaga o pendrive inteiro)
1. Confira qual é o pendrive com `lsblk -o NAME,SIZE,TRAN,MODEL`. **Confirme pelo tamanho e por `TRAN=usb`.**
2. Valide o hash antes de gravar:
   ```bash
   sha256sum -c agyos-YYYY.MM.DD-x86_64.iso.sha256
   ```
3. Grave (troque `/dev/sdX` pelo pendrive certo):
   ```bash
   sudo dd bs=4M if=agyos-YYYY.MM.DD-x86_64.iso of=/dev/sdX conv=fsync status=progress
   ```

---

## 3. Dar boot e rodar o instalador guiado

1. Espete o pendrive, ligue o computador e abra o menu de boot (no IdeaPad: `F12` ou botão Novo). Escolha o pendrive em modo **UEFI**.
2. No menu do `systemd-boot`, deixe entrar em **`AgyOS — Instalador Live (x86_64, UEFI)`**.
3. O teclado já sobe em **ABNT2**. Na tela inicial do `tty1`, aperte **Enter** para iniciar o instalador guiado (`bash /opt/agyos-kit/install.sh`).
4. **Internet:** se estiver no cabo, segue direto. Se estiver no Wi-Fi, o instalador abre o passo com `iwctl` (lista a interface, escaneia redes e pede o nome e a senha do Wi-Fi).
5. **Identidade:** digite o nome do usuário (ex.: `joao`), o hostname (`Enter` mantém `agyos`) e o fuso horário (`Enter` mantém `America/Sao_Paulo`).
6. **Trava dupla antes de apagar o SSD:**
   - Veja a lista `lsblk` e digite o disco do sistema (ex.: `/dev/sda`).
   - Redigite exatamente o mesmo caminho.
   - Digite exatamente: `APAGAR TODO O SSD`.
7. **HD secundário (opcional):** se tiver um segundo disco para `/mnt/arquivo`, informe a partição (ex.: `/dev/sdb1`) e confirme o UUID detectado. Se não quiser mexer nisso agora, aperte **Enter** para pular.
8. **Senhas (digitadas diretamente por você no terminal):**
   - O `pacstrap` instala os **80 pacotes** base (`core`/`extra`).
   - O script de chroot roda a partir de `/root/.agyos-chroot.sh` (fora de `/mnt/tmp`, onde o `arch-chroot` monta um `tmpfs`) e lê diretamente de `/dev/tty`.
   - Digite a senha do **`root`** duas vezes e depois a senha do seu usuário duas vezes. Nada aparece enquanto você digita; se as senhas não coincidirem, ele avisa em português e repete até bater.
9. **Ferramentas do agente (opcional na instalação, recomendável):**
   - Ao final, o instalador pergunta se já quer baixar (como usuário comum, sem login pessoal) `agy`, BrowserOS neo (`v0.52.1.1+`, MCP `9010`), Obscura, DeskDive e OfficeCLI — todos validados por SHA-256/512. Cada item roda isolado: se um falhar, os outros continuam e aparece um resumo claro com o comando para repetir depois.
   - Se pular, dá para instalar depois no primeiro boot.
10. Quando aparecer **`Instalacao do AgyOS concluida!`** (o script já roda `sync` antes):
    ```bash
    umount -R /mnt
    reboot
    ```
    Retire o pendrive quando a tela apagar.

### Se algo interromper no meio (`--resume`)
Rode:
```bash
bash /opt/agyos-kit/install.sh --resume
```
O modo retomada lê `/mnt/var/lib/agyos-install.state`, pula `sfdisk`, `mkfs`, `pacstrap` e `fstab` quando já concluídos e continua exatamente de onde parou — sem reparticionar nem apagar nada.

---

## 4. Primeiro boot e etapas guiadas

1. O computador abre na tela gráfica de login do AgyOS (`ReGreet` com a logo ao fundo, campos grandes em **22 px** e último usuário lembrado). No primeiro login e nos reboots seguintes, o usuário criado já vem selecionado — basta digitar a senha.
2. O `labwc` abre a barra `waybar` no topo (rede, volume travado em 100%, RAM) e o `foot` maximizado rodando o `agy`.
   - **Saída de emergência:** `Ctrl+Alt+Enter` abre um `bash` separado; `Ctrl+Alt+F2` vai para um TTY puro; `Super+L` bloqueia a tela.
3. **Conectar contas (sempre guiado por você, nunca automático):**
   ```bash
   agy login
   ```
4. **Wi-Fi (se precisar trocar de rede):**
   ```bash
   nmcli device wifi list
   nmcli --ask device wifi connect "NOME_DA_REDE"
   ```
5. **Ferramentas extras (se pulou no instalador):**
   ```bash
   curl -fsSL https://antigravity.google/cli/install.sh | bash
   agyos-browser-update
   agyos-browser --setup-mcp
   agyos-tools-setup --all
   ```
6. **Mãos (`ydotool`) e pontes privadas na Tailscale (opcional):**
   ```bash
   systemctl --user enable --now ydotoold.service
   agyos-tailscale-setup --login
   agyos-tailscale-setup --enable
   ```
   A ponte `agyos-mcp-bridge` escuta só em `127.0.0.1:9021` (para não colidir com as portas `9010`/`9011` do BrowserOS neo) e recusa qualquer `Host` fora da sua tailnet (`403`). A publicação usa apenas `tailscale serve`, nunca `funnel`.
7. **Correção de fase do microfone (só se os canais L/R vierem invertidos em 180°):**
   ```bash
   agyos-mic-fix --apply
   ```
   Para reverter: `agyos-mic-fix --remove`.
8. **Pacotes sob demanda** (`tesseract`, `whisper-cpp`, `wtype`, `wf-recorder`, `rclone`, `uv`, `github-cli`, `yt-dlp`, `pandoc-cli`):
   ```bash
   agyos-extras
   ```

---

## 5. Checklist rápido para validar o sistema novo

- [ ] **Boot e login:** tela `ReGreet` com logo, campos grandes e usuário pré-selecionado; entra com senha e abre `waybar` + `foot` + `agy`.
- [ ] **Menu:** clicar no logo `AgyOS` abre o `fuzzel`; clicar de novo ou apertar `Esc` fecha.
- [ ] **Rede:** `nmcli general status` e `ping -c 2 archlinux.org`.
- [ ] **Navegador, documentos e MCP `9010`:** rode `agyos-browser` (abre em Wayland puro). Para documentos Office, `agyos-browser --open ~/documentos/arquivo.docx` gera prévia HTML com `officecli` e abre no BrowserOS neo. Confira `agyos-browser --check` e `agy mcp list`.
- [ ] **Olhos, mãos e OfficeCLI:** `obscura --version`, `deskdive --version`, `officecli --version`, `ls -l /dev/uinput` (`0660 root:input`) e `systemctl --user is-active ydotoold.service`.
- [ ] **Sudo restrito:** `sudo -l` deve mostrar `(root) NOPASSWD: /usr/bin/pacman, /usr/bin/snapper`.
- [ ] **Snapshot e rollback:** `sudo /usr/bin/snapper -c root list` deve mostrar o snapshot `1` (`instalacao-inicial-agyos`). Para desfazer mudanças futuras, use `agyos-rollback`.
- [ ] **Medição inicial:** `agyos-medir --save --label "primeiro-boot-limpo"`.

---

## Conclusão

Se o instalador travar por queda de internet ou erro humano, não recomece formatando: use `--resume`. Se o agente fizer bobagem no sistema, volte um snapshot com `agyos-rollback`. É assim que um Linux leve para IA fica seguro de usar sem virar burocracia.
