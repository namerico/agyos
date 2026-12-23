# Plano de medição — AgyOS

O AgyOS existe para ser leve de verdade em **4 GB de RAM** e evoluir com base em números, não em sensação.

## Metas da v1

| Métrica | Meta | Como medir | Onde fica salvo |
|---|---|---|---|
| RAM em repouso (gráfico aberto, sem navegador) | **< 800 MB** | `agyos-medir --save --label "repouso"` | `~/agente/medicoes.md` |
| Sistema instalado em `/` | **< 12 GB** | `btrfs filesystem usage -h /` (incluído no `agyos-medir`) | `~/agente/medicoes.md` |
| Uso real sem travar (`agy` + BrowserOS neo poucas abas) | Sem travamento nem swap thrashing | Abrir `agy` + BrowserOS neo (3–4 abas) e checar `free -m` / `htop` | `~/agente/medicoes.md` |
| Tempo de boot | Registrar linha de base e evitar regressão | `systemd-analyze` e top 10 de `blame` (incluídos no `agyos-medir`) | `~/agente/medicoes.md` |

## Quando medir

1. **Primeiro boot limpo** (logo após instalar `agy` + BrowserOS neo, mas com BrowserOS **fechado**):
   ```bash
   agyos-medir --save --label "primeiro-boot-limpo"
   ```
2. **Em carga real** (`agy` em uso + BrowserOS neo aberto com 3 abas comuns):
   ```bash
   agyos-medir --save --label "carga-agy-browser-3-abas"
   ```
3. **Antes e depois de qualquer mudança estrutural** (enxugar `linux-firmware`, trocar fonte, ligar serviço novo, atualizar kernel):
   ```bash
   agyos-medir --save --label "antes: enxugar linux-firmware"
   # faz a mudanca e reinicia se necessario
   agyos-medir --save --label "depois: enxugar linux-firmware"
   ```

## Detalhamento útil quando algo passar da meta

- **Quem está comendo RAM:** `ps -eo rss,comm --sort=-rss | head -n 15` (em KiB).
- **Quem está comendo disco no SSD:** `sudo du -xhd2 / | sort -h | tail -n 20` (vai pedir tua senha).
- **Quanto os snapshots ocupam:** `sudo btrfs filesystem du -s /.snapshots/*` (ou `sudo /usr/bin/snapper -c root list`).
- **Tamanho do BrowserOS neo (atual + anterior):** `du -sh ~/.local/opt/browseros/versions/*`.

## Tabela de referência para acompanhar evolução

Copie os resultados reais de `~/agente/medicoes.md` quando quiser comparar marcos:

| Data | Marco | RAM em repouso | RAM c/ browser (3 abas) | Disco `/` | Boot total | Decisão |
|---|---|---:|---:|---:|---:|---|
| _pendente_ | Primeiro boot limpo | _?_ MiB | — | _?_ GiB | _?_ s | Linha de base |
| _pendente_ | Após enxugar `linux-firmware` | _?_ MiB | — | _?_ GiB | _?_ s | Manter / reverter |
| _pendente_ | 1 semana de uso real | _?_ MiB | _?_ MiB | _?_ GiB | _?_ s | Avaliar cortes |
