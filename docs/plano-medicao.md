# Plano de medição — AgyOS

O AgyOS existe para ser leve de verdade em **4 GB de RAM** e evoluir com base em números, não em sensação.

## Metas da v1

| Métrica | Meta | Como medir | Onde fica salvo |
|---|---|---|---|
| RAM em repouso (gráfico aberto, sem navegador) | **< 800 MB** | `agyos-medir --save --label "repouso"` | `~/agente/medicoes.md` |
| Sistema instalado em `/` | **< 12 GB** | `btrfs filesystem usage -h /` (incluído no `agyos-medir`) | `~/agente/medicoes.md` |
| Uso real sem travar (`agy` + BrowserOS neo poucas abas) | Sem travamento nem swap thrashing | Abrir `agy` + BrowserOS neo (3–4 abas) e checar `free -m` / `htop` | `~/agente/medicoes.md` |
| Tempo de boot | Registrar linha de base e evitar regressão | `systemd-analyze` e top 10 de `blame` (incluídos no `agyos-medir`) | `~/agente/medicoes.md` |

## Resultados medidos até 24/12/2026

| Ambiente / Marco | RAM em repouso (sem browser) | RAM com BrowserOS neo | Disco `/` | Boot total | Pacotes (total / explícitos) |
|---|---:|---:|---:|---:|---:|
| **Meta v1** | **< 800 MB** | Uso fluido | **< 12 GB** | Linha de base | Mínimo útil |
| **VM limpa QEMU/KVM (4 GB RAM, 32 GB virtio)** — 24/12/2026 | **665 MiB** (`labwc`+`waybar`+`foot`+`agy`) | **966 MiB** (tela inicial, 0 abas pesadas) | **3,54–3,59 GiB** (com `agy`, BrowserOS neo, Obscura, DeskDive, OfficeCLI) | **6,070 s** (`751 ms` + `1,388 s` + `3,930 s`) | **508 / 79** *(+`xdg-utils` na build final)* |
| **IdeaPad 320-14IKB real (i3-6006U, 4 GB RAM, uso diário)** — 24/12/2026 | _pendente fechar extras_ | **2066 MiB** (uso real) | **10,05 GiB** (com uso real) | **14,2 s** | **582 / 89** |

> A diferença de disco e RAM entre a VM limpa (`3,59 GiB` / `966 MiB`) e o IdeaPad em uso (`10,05 GiB` / `2066 MiB`) mostra bem o peso do que se acumula depois da instalação: abas abertas, perfis, caches e extras fora da ISO.

## Quando medir

1. **Primeiro boot limpo** (BrowserOS **fechado**):
   ```bash
   agyos-medir --save --label "primeiro-boot-limpo"
   ```
2. **Em carga real** (`agy` em uso + BrowserOS neo aberto com 3 abas comuns):
   ```bash
   agyos-medir --save --label "carga-agy-browser-3-abas"
   ```
3. **Antes e depois de qualquer mudança estrutural** (enxugar `linux-firmware`, ligar serviço novo, atualizar kernel):
   ```bash
   agyos-medir --save --label "antes: enxugar linux-firmware"
   # faz a mudanca e reinicia se necessario
   agyos-medir --save --label "depois: enxugar linux-firmware"
   ```

## Detalhamento útil quando algo passar da meta

- **Quem está comendo RAM:** `ps -eo rss,comm --sort=-rss | head -n 15` (em KiB).
- **Quem está comendo disco no SSD:** `sudo du -xhd2 / | sort -h | tail -n 20` (pede sua senha).
- **Quanto os snapshots ocupam:** `sudo btrfs filesystem du -s /.snapshots/*` (ou `sudo /usr/bin/snapper -c root list`).
- **Tamanho do BrowserOS neo (atual + anterior):** `du -sh ~/.local/opt/browseros/versions/*`.
