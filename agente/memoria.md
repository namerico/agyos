# Memória operacional — AgyOS

Notas curtas e úteis sobre este IdeaPad 320-14IKB que o `agy` deve lembrar entre sessões.

## Hardware confirmado
- Modelo: Lenovo IdeaPad 320-14IKB
- CPU / GPU: Intel Core i3-6006U (2C/4T, 2,0 GHz), Intel HD Graphics 520
- RAM: 4 GB DDR4 soldados (+1 slot livre; projetar para 4 GB)
- Discos: SSD 128 GB (sistema, Btrfs zstd) + HD 500 GB (`/mnt/arquivo`, preservado)
- Tela: 14" 1366×768 | Teclado: ABNT2 | Rede: Wi-Fi 802.11ac, BT 4.1
- Chipset Wi-Fi exato (`lspci -k`): _preencher no primeiro boot_

## Estado inicial
- Usuário: `namericonunes` | Hostname: `agyos`
- Kernel: `linux` padrão
- Login: `greetd` + `tuigreet` → `labwc` → `foot` fullscreen (`agyos-session`)
- Browser: BrowserOS neo sob demanda (`agyos-browser`, MCP `http://127.0.0.1:9010/mcp`)
- Olhos / mãos / headless: `DeskDive` (MCP captura em Wayland), `ydotool` (grupo `input`), `Obscura` (headless)
- Pontes remotas: `agyos-mcp-bridge` (`127.0.0.1:9011`) + `tailscale serve` (nunca Funnel), validando `Host` da tailnet
- Microfone interno: canais L/R podem vir em fase invertida (180°); aplicar `agyos-mic-fix --apply` se o áudio se cancelar

## Propostas de adaptação pendentes
- [ ] Conferir chipset Wi-Fi no primeiro boot e avaliar trocar `linux-firmware` pelos submódulos exatos.
- [ ] Avaliar após 1 semana se `ttf-jetbrains-mono-nerd` (232 MiB) compensa ou se `ttf-dejavu` basta.
