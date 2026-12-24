# Memória operacional — AgyOS

Preenchida automaticamente no primeiro uso pelo `agy`.

## Hardware
- CPU / GPU: _preencher com `lscpu` e `lspci -k | grep -A3 -E 'Network|VGA'`_
- RAM / disco: projetado para 4 GB de RAM e SSD compacto
- Bateria: verificar se o equipamento usa bateria saudável ou tomada direta

## Estado base
- Kernel: `linux` padrão
- Login: `greetd` + `cage` + `gtkgreet` (imagem/logo AgyOS e campos grandes) → `labwc` → `foot` fullscreen (`agyos-session`)
- Browser principal: BrowserOS neo sob demanda (`agyos-browser`, MCP `http://127.0.0.1:9010/mcp`)
- Olhos / mãos / headless / office: `DeskDive` (captura em Wayland), `ydotool` (grupo `input`), `Obscura` (headless), `OfficeCLI`
- Pontes remotas: `agyos-mcp-bridge` (`127.0.0.1:9021`) + `tailscale serve` (nunca Funnel), validando `Host` da tailnet
- Microfone interno: se L/R vierem em fase invertida (180°), aplicar `agyos-mic-fix --apply`
