#!/bin/bash
# openhop — GitHub Codespaces edition (Linux, NO systemd).
#
# The regular Linux installer (install.sh) needs systemd user services and a
# root keeper service. Codespaces has neither, so this edition does the same
# job by hand:
#   - warp-svc started directly with nohup        (instead of a systemd unit)
#   - keeper + guard as plain background processes (instead of services)
#   - same lane shim, same local-proxy WARP mode on port 40000
#
# Based on openhop's Linux scripts (MIT, see LICENSE). Internal names still
# use the old "opencode-unlimited" prefix, like upstream.
set -u

BRAND="opencode-unlimited"
DEST="$HOME/.local/share/$BRAND"
SHIM="$HOME/.local/bin/opencode"

say(){ echo "  $*"; }
ok(){ echo -e "  \e[32m✓\e[0m $*"; }
bad(){ echo -e "  \e[31m✗\e[0m $*"; }
die(){ bad "$*"; exit 1; }

SRC="$(cd "$(dirname "${BASH_SOURCE[0]:-}")" 2>/dev/null && pwd)"
if [ -n "$SRC" ] && [ -d "$SRC/scripts" ]; then
  SCRIPTS_SRC="$SRC/scripts"
elif [ -d "$DEST/scripts" ]; then
  SCRIPTS_SRC="$DEST/scripts"
  SRC="$DEST"
else
  die "run me from the extracted openhop-codespaces folder (scripts/ not found next to me)"
fi

echo ""
echo "  ==================================================="
echo "  openhop — Codespaces edition (no systemd)"
echo "  ==================================================="
echo ""

# ---------------------------------------------------------------- preflight
command -v python3 >/dev/null 2>&1 || die "python3 required"
command -v curl    >/dev/null 2>&1 || die "curl required"
sudo -n true 2>/dev/null || die "passwordless sudo required (the Codespaces 'vscode' user has it by default)"
ok "passwordless sudo works"
if [ -e /dev/net/tun ]; then
  ok "/dev/net/tun present"
else
  bad "/dev/net/tun missing — WARP proxy mode may still work, but warp-svc can refuse to start; continuing"
fi
say "systemd is NOT required in this edition"

# ---------------------------------------------------------------- opencode CLI
OC_REAL=""
if [ -x "$HOME/.opencode/bin/opencode" ]; then
  OC_REAL="$HOME/.opencode/bin/opencode"
elif command -v opencode >/dev/null 2>&1; then
  OC_REAL="$(command -v opencode)"
fi
if [ -z "$OC_REAL" ]; then
  say "opencode CLI not found — installing (official installer)"
  if curl -fsSL https://opencode.ai/install 2>/dev/null | bash >/dev/null 2>&1; then
    [ -x "$HOME/.opencode/bin/opencode" ] && OC_REAL="$HOME/.opencode/bin/opencode"
  fi
  [ -n "$OC_REAL" ] || die "opencode install failed — do it yourself: https://opencode.ai/install"
  ok "opencode installed"
else
  ok "opencode found: $OC_REAL"
fi

# ---------------------------------------------------------------- warp-cli
WARP=""
if command -v warp-cli >/dev/null 2>&1; then WARP="$(command -v warp-cli)"
elif [ -x /usr/bin/warp-cli ]; then WARP=/usr/bin/warp-cli
elif [ -x "$HOME/.local/bin/warp-cli" ]; then WARP="$HOME/.local/bin/warp-cli"
fi
if [ -z "$WARP" ]; then
  command -v apt-get >/dev/null 2>&1 || die "no apt-get and no warp-cli — install cloudflare-warp for your distro first, then re-run"
  say "warp-cli not found — installing cloudflare warp client (Debian/Ubuntu repo)"
  sudo apt-get update -qq >/dev/null 2>&1
  sudo apt-get install -y -qq curl gpg lsb-release >/dev/null 2>&1
  curl -fsSL https://pkg.cloudflareclient.com/pubkey.gpg \
    | sudo gpg --yes --dearmor -o /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg >/dev/null 2>&1
  echo "deb [signed-by=/usr/share/keyrings/cloudflare-warp-archive-keyring.gpg] https://pkg.cloudflareclient.com/ $(lsb_release -cs) main" \
    | sudo tee /etc/apt/sources.list.d/cloudflare-client.list >/dev/null
  sudo apt-get update -qq >/dev/null 2>&1
  sudo apt-get install -y -qq cloudflare-warp >/dev/null 2>&1
  command -v warp-cli >/dev/null 2>&1 && WARP="$(command -v warp-cli)"
  [ -n "$WARP" ] || die "warp-cli install failed — see https://pkg.cloudflareclient.com/"
  ok "cloudflare warp installed"
else
  ok "warp-cli found: $WARP"
fi

sw(){ sudo -n "$WARP" --accept-tos "$@" >/dev/null 2>&1 && return 0; sudo -n "$WARP" "$@" >/dev/null 2>&1; }
swo(){ sudo -n "$WARP" --accept-tos "$@" 2>/dev/null && return 0; sudo -n "$WARP" "$@" 2>/dev/null; }

# ---------------------------------------------------------------- scripts
mkdir -p "$DEST/scripts" "$DEST/logs" "$DEST/guard" "$DEST/keeper" "$DEST/lane" "$HOME/.local/bin"
cp "$SCRIPTS_SRC"/*.sh "$DEST/scripts/"
cp "$SRC/start-openhop.sh" "$SRC/stop-openhop.sh" "$DEST/" 2>/dev/null || true
chmod +x "$DEST/scripts/"*.sh "$DEST/start-openhop.sh" "$DEST/stop-openhop.sh" 2>/dev/null || true
ln -sf "$DEST/scripts/zen-hop.sh" "$HOME/.local/bin/${BRAND}-hop"
ln -sf "$DEST/scripts/doctor.sh"  "$HOME/.local/bin/${BRAND}-doctor"
ln -sf "$DEST/start-openhop.sh" "$HOME/.local/bin/openhop-start"
ln -sf "$DEST/stop-openhop.sh"  "$HOME/.local/bin/openhop-stop"
touch "$DEST/vps.flag"   # remote box: always isolated proxy mode, protects the connection
ok "scripts in $DEST"

# ---------------------------------------------------------------- warp-svc + tunnel
if pgrep -x warp-svc >/dev/null 2>&1; then
  ok "warp-svc already running"
else
  say "starting warp-svc manually (no systemd in Codespaces)..."
  nohup sudo warp-svc >>"$DEST/logs/warp-svc.log" 2>&1 &
  sleep 3
  pgrep -x warp-svc >/dev/null 2>&1 \
    && ok "warp-svc started" \
    || die "warp-svc did not start — check $DEST/logs/warp-svc.log (missing /dev/net/tun?)"
fi

sw registration new >/dev/null 2>&1 || true
sw mode proxy
sw proxy port 40000
sw connect
CONNECTED=0
for i in $(seq 1 10); do
  sleep 3
  swo status 2>/dev/null | head -1 | grep -q Connected && { CONNECTED=1; break; }
done
[ "$CONNECTED" = 1 ] \
  && ok "warp tunnel: connected (local proxy, port 40000)" \
  || bad "warp not up yet — the keeper will keep retrying every 45s"

# ---------------------------------------------------------------- tor fallback (auto_tor parity with the Windows app)
# When every fresh WARP address is already used up, the guard pauses WARP
# rotation and resumes chats through Tor (via a local Privoxy HTTP bridge
# on 8118, because OpenCode/Bun only speaks HTTP proxies). Best-effort:
# OpenHop works without it, exactly like before.
if ! command -v tor >/dev/null 2>&1; then
  say "installing tor + privoxy (auto_tor fallback)..."
  sudo apt-get install -y -qq tor privoxy >/dev/null 2>&1 || true
fi
if command -v tor >/dev/null 2>&1; then
  grep -q "^listen-address" /etc/privoxy/config 2>/dev/null || echo "listen-address 127.0.0.1:8118" | sudo tee -a /etc/privoxy/config >/dev/null 2>&1 || true
  grep -q "^forward-socks5" /etc/privoxy/config 2>/dev/null || echo "forward-socks5 / 127.0.0.1:9050 ." | sudo tee -a /etc/privoxy/config >/dev/null 2>&1 || true
  sudo service tor start >/dev/null 2>&1 || true
  sudo service privoxy start >/dev/null 2>&1 || true
  pgrep -x tor >/dev/null 2>&1 && ok "tor fallback ready (privoxy http://127.0.0.1:8118 -> tor socks5 9050)" || bad "tor did not start — auto_tor fallback unavailable, WARP-only as before"
fi

# ---------------------------------------------------------------- keeper + guard (background processes)
bash "$DEST/start-openhop.sh"

# ---------------------------------------------------------------- TUI shim (the lane)
if [ "$OC_REAL" = "$SHIM" ]; then
  cp "$SHIM" "$DEST/real-opencode" && OC_REAL="$DEST/real-opencode"
fi
printf '#!/usr/bin/env bash\nexport OUC_REAL_BIN="%s"\nexec bash "%s/scripts/zen-lane.sh" "$@"\n' "$OC_REAL" "$DEST" > "$SHIM"
chmod +x "$SHIM"
ok "opencode entry → lane (fresh edge + /64 per launch)"

# ---------------------------------------------------------------- verify end to end
say "checking that OpenCode's traffic leaves through WARP..."
CF_TRACE=$(timeout 12 curl -x http://127.0.0.1:40000 -s -m 10 https://cloudflare.com/cdn-cgi/trace 2>/dev/null || true)
V6=$(echo "$CF_TRACE" | grep "^ip=" | cut -d= -f2)
WARP_STATUS=$(echo "$CF_TRACE" | grep "^warp=" | cut -d= -f2)
if [ "$WARP_STATUS" = "on" ] || [ "$WARP_STATUS" = "plus" ]; then
  ok "egress is cloudflare (warp verified): $V6"
elif [ -n "$V6" ]; then
  case "$V6" in
    2606:*|2a09:*|104.28.*|8.29.*) ok "egress is cloudflare (warp): $V6" ;;
    *) bad "egress is not warp yet ($V6) — give it a minute, then run: ${BRAND}-doctor" ;;
  esac
else
  bad "no egress through warp yet — give it a minute, then run: ${BRAND}-doctor"
fi

# ---------------------------------------------------------------- PATH
if ! grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' "$HOME/.bashrc" 2>/dev/null; then
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bashrc"
  ok "added ~/.local/bin to PATH in ~/.bashrc"
fi

echo ""
ok "DONE. Close & reopen your terminal, then just run:  opencode"
say "first launch: opencode sets up its device identity — if it asks to login, do it once (free)"
echo ""
say "free limit while you work? zen-guard gets a new IP and sends 'continue' by itself."
say "health check: ${BRAND}-doctor   ·   fresh IP now: ${BRAND}-hop"
say "after the Codespace stops/restarts, bring it back with: openhop-start"
echo ""
