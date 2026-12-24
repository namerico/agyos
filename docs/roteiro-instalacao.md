# Roteiro de instalação — AgyOS

Passo a passo para instalar o AgyOS no **Lenovo IdeaPad 320-14IKB** usando um pendrive live do Arch Linux.
O **SSD de 128 GB** será apagado inteiro. O **HD de 500 GB** nunca é formatado pelo script — só é montado em `/mnt/arquivo` com `nofail`.

---

## 0. Antes de espetar o pendrive

O pendrive do AgyOS usa **Ventoy** (GPT/UEFI) com tudo num lugar só:
- Na raiz da partição de dados (`Ventoy`): a ISO `archlinux-2026.12.01-x86_64.iso` e a pasta `agyos/` completa.

No IdeaPad, entre na BIOS/UEFI (`F2` ou botão Novo na lateral) e confirme:
- **Boot Mode:** `UEFI` (não Legacy/CSM).
- **Secure Boot:** `Disabled`.

---

## 1. Subir pelo Ventoy, escolher o Arch e conectar no Wi-Fi

1. Ligue o notebook com o pendrive espetado e abra o menu de boot (`F12` ou botão Novo).
2. Escolha o pendrive USB (entrada UEFI).
3. No menu do **Ventoy**, selecione **`archlinux-2026.12.01-x86_64.iso`** e dê Enter em **Boot in normal mode**.

Quando cair no prompt `root@archiso ~ #`:

1. Ajuste o teclado para ABNT2:
   ```bash
   loadkeys br-abnt2
   ```
2. Confirme que subiu em UEFI (precisa listar arquivos sem erro):
   ```bash
   ls /sys/firmware/efi/efivars
   ```
3. Conecte no Wi-Fi com `iwctl`:
   ```bash
   iwctl
   ```
   Dentro do prompt do `iwctl`:
   ```text
   device list
   station wlan0 scan
   station wlan0 get-networks
   station wlan0 connect "NOME_DA_REDE"
   exit
   ```
   *(A senha do Wi-Fi é digitada ali mesmo. Se o nome da interface não for `wlan0`, use o que apareceu em `device list`.)*
4. Teste a internet:
   ```bash
   curl -I https://archlinux.org
   ```

---

## 2. Rodar o `install.sh`

1. O mesmo pendrive do Ventoy já está espetado. Ache a **partição de dados do Ventoy** (rótulo `Ventoy`, ~14,9 GB, geralmente exFAT — **não** é a partição `VTOYEFI` de ~32 MB) e monte em `/root/kit`:
   ```bash
   lsblk -f
   mkdir -p /root/kit
   mount /dev/disk/by-label/Ventoy /root/kit
   cd /root/kit/agyos
   ```
   *(Se preferir montar pelo nome da partição que apareceu no `lsblk -f`, use por exemplo `mount /dev/sdX1 /root/kit`. Usar `/root/kit` evita conflito com o `/mnt` que o instalador desmonta e remonta no SSD.)*
   *(Se o `mount` disser que a partição já está ocupada pelo Ventoy, rode `lsblk -f` e use `-o ro` só para leitura: `mount -o ro /dev/disk/by-label/Ventoy /root/kit` — o `install.sh` copia o kit inteiro para `/root/agyos-kit` antes de mexer no SSD.)*
2. Rode o instalador:
   ```bash
   bash install.sh
   ```
3. O script vai mostrar todos os discos (`lsblk`) e pedir **duas travas** antes de apagar qualquer coisa:
   - Caminho exato do SSD de 128 GB (ex.: `/dev/sda` — **confirme pelo tamanho de ~119 GB e pelo modelo**).
   - Redigitar o mesmo caminho.
   - Digitar exatamente: `APAGAR TODO O SSD`.
4. Depois ele pergunta a partição do **HD de 500 GB** (ex.: `/dev/sdb1`). Se não tiver certeza na hora, aperte **Enter** para pular e configurar depois com calma. Ele **nunca** formata esse HD — só lê o UUID e o tipo de filesystem e grava uma linha com `nofail` no `/etc/fstab`.
5. **Onde você digita senhas:** dentro da etapa do `arch-chroot` (agora executada via arquivo `/tmp/agyos-chroot.sh`, com `/dev/tty` livre), o script vai pedir:
   - **Senha do `root`** (duas vezes — nada aparece enquanto digita; se errar, ele repete até coincidir).
   - **Senha do usuário `namericonunes`** (duas vezes; mesmo comportamento).
   - **Se a instalação parar no meio depois de particionar:** rode `bash install.sh --resume`. Ele detecta as partições e pula o `sfdisk`/`mkfs` sem apagar nada que já foi instalado.
6. No fim, quando aparecer `Instalacao base concluida!`:
   ```bash
   umount -R /mnt
   reboot
   ```
   Retire o pendrive do Arch quando a tela apagar.

---

## 3. Primeiro boot e etapas guiadas (como usuário comum)

1. O notebook deve cair na tela de login em texto do **`tuigreet`**.
   - Usuário: `namericonunes`
   - Senha: a senha que você definiu no passo 2.
2. O `labwc` abre o `foot` em tela cheia. Como o `agy` ainda não está instalado, o wrapper `agyos-session` avisa e te deixa num `bash` comum.
3. Conecte no Wi-Fi pelo `nmcli` (agora quem manda na rede é o NetworkManager):
   ```bash
   nmcli device wifi list
   nmcli --ask device wifi connect "NOME_DA_REDE"
   ```
   *(Usar `--ask` evita deixar a senha do Wi-Fi no histórico do bash.)*
4. Instale o **`agy`** como usuário comum (script oficial da Google, valida SHA-512):
   ```bash
   curl -fsSL https://antigravity.google/cli/install.sh | bash
   ```
   Feche e reabra o shell (ou rode `export PATH="$HOME/.local/bin:$PATH"`), depois faça login:
   ```bash
   agy login
   ```
5. Baixe e ative o **BrowserOS neo** (AppImage oficial, valida SHA-256) e registre o MCP na porta **`9010`**:
   ```bash
   agyos-browser-update
   agyos-browser --setup-mcp
   agy mcp list
   ```
6. **Se o microfone interno soar mudo ou oco (fase invertida 180° no IdeaPad):**
   ```bash
   agyos-mic-fix --apply
   ```
   *(Para desfazer em qualquer outro PC: `agyos-mic-fix --revert`.)*
7. **Ferramentas opcionais do agente (guiadas, com confirmação e SHA-256):**
   - **Obscura** (navegador invisível em Rust) e **DeskDive** (olhos via MCP; em Wayland faz captura):
     ```bash
     agyos-tools-setup --all
     ```
   - **ydotool** (mãos em Wayland, restrito ao grupo `input` via udev `0660`):
     ```bash
     systemctl --user enable --now ydotoold.service
     ```
   - **Pontes MCP privadas na Tailscale (somente `tailscale serve`, nunca Funnel):**
     ```bash
     agyos-tailscale-setup --login
     agyos-tailscale-setup --enable
     agyos-mcp-bridge
     ```
     O script `agyos-tailscale-setup --login` abre a autenticação da Tailscale só quando você confirma. A ponte `agyos-mcp-bridge` escuta exclusivamente em `127.0.0.1:9011` e recusa qualquer requisição cujo header `Host` não bata com o endereço da sua tailnet.
8. Confira se o `agy` abre na pasta `~/agente` com `--mode accept-edits`:
   ```bash
   agy-ok
   ```

---

## 4. Checklist de testes (não pule nenhum)

- [ ] **Boot e login:** reinicie (`sudo reboot` — vai pedir tua senha) e confirme que cai no `tuigreet` e entra direto no `foot` em tela cheia com `agy`.
- [ ] **Teclado ABNT2:** teste `ç`, `~`, `^`, `/` e `?` tanto no login quanto no `foot`.
- [ ] **Saída de emergência:** aperte `Ctrl+Alt+Enter` e veja se abre um `bash` separado. Teste também sair do `agy` (`/exit` ou `Ctrl+C`): o `foot` deve voltar para um `bash` comum sem fechar a sessão.
- [ ] **Rede:** `nmcli general status` e `ping -c 3 archlinux.org`.
- [ ] **Áudio e brilho:** teclas de volume e brilho (ou `wpctl status` / `brightnessctl`).
- [ ] **BrowserOS neo + MCP:** rode `agyos-browser` (ou `Super+b`), espere o MCP subir, e teste `agyos-browser --check`. Feche com `agyos-browser --stop` quando terminar.
- [ ] **HD `/mnt/arquivo`:** se configurou na instalação, rode `ls /mnt/arquivo` e `mountpoint /mnt/arquivo`.
- [ ] **Sudo restrito:**
  - `sudo /usr/bin/snapper -c root list` → **não** deve pedir senha e deve gravar em `/var/log/sudo-agyos.log`.
  - `sudo ls /root` → **deve** pedir tua senha.
- [ ] **Snapshot e rollback:**
  ```bash
  sudo /usr/bin/snapper -c root create -c number -d "teste-rollback"
  sudo touch /etc/agyos-teste-rollback
  agyos-rollback --list
  agyos-rollback   # escolha o snapshot "teste-rollback"
  ls /etc/agyos-teste-rollback   # deve ter sumido
  ```
- [ ] **Primeira medição:** reinicie, não abra o navegador, abra um shell de emergência (`Ctrl+Alt+Enter`) e rode:
  ```bash
  agyos-medir --save --label "primeiro-boot-limpo"
  ```
- [ ] **Chipset Wi-Fi (para enxugar `linux-firmware` depois):**
  ```bash
  lspci -k | grep -A3 -E 'Network|VGA'
  ```
  Anote o modelo em `~/agente/memoria.md`.

---

## 5. Como voltar se um dia nem o boot subir

1. Suba o pendrive do Arch e rode `lsblk` para ver a partição Btrfs do SSD (ex.: `/dev/sda2`).
2. Monte a raiz do Btrfs e troque o `@` por um snapshot antigo:
   ```bash
   mount -o subvol=/ /dev/sda2 /mnt
   ls /mnt/@snapshots
   mv /mnt/@ /mnt/@.quebrado-$(date +%Y%m%d)
   btrfs subvolume snapshot /mnt/@snapshots/NUMERO/snapshot /mnt/@
   umount /mnt
   reboot
   ```
3. Depois que voltar e conferir que está tudo certo, apague o `@.quebrado-...` só quando quiser liberar espaço.

---

## 6. Backup inicial no HD de 500 GB (opcional na hora, recomendado na primeira semana)

```bash
agyos-backup --init
agyos-backup
```
A senha do `restic` é pedida no terminal e nunca fica salva no Git.
