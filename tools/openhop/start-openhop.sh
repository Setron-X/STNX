#!/bin/bash
# openhop (Codespaces edition) — start everything by hand.
# Codespaces has no systemd, so warp-svc + keeper + guard are plain
# background processes here. Safe to re-run: already-running parts are skipped.
set -u

BRAND="opencode-unlimited"
DEST="$HOME/.local/share/$BRAND"
mkdir -p "$DEST/logs" "$DEST/guard" "$DEST/keeper" "$DEST/lane"

WARP="${OUC_WARP_BIN:-}"
if [ -z "$WARP" ]; then
  if command -v warp-cli >/dev/null 2>&1; then WARP="$(command -v warp-cli)"
  elif [ -x /usr/bin/warp-cli ]; then WARP=/usr/bin/warp-cli
  elif [ -x "$HOME/.local/bin/warp-cli" ]; then WARP="$HOME/.local/bin/warp-cli"
  fi
fi
[ -n "$WARP" ] || { echo "warp-cli not found — run setup-codespaces.sh first"; exit 1; }

sw(){ sudo -n "$WARP" --accept-tos "$@" >/dev/null 2>&1 && return 0; sudo -n "$WARP" "$@" >/dev/null 2>&1; }
swo(){ sudo -n "$WARP" --accept-tos "$@" 2>/dev/null && return 0; sudo -n "$WARP" "$@" 2>/dev/null; }
say(){ echo "  $*"; }
ok(){ echo -e "  \e[32m✓\e[0m $*"; }
bad(){ echo -e "  \e[31m✗\e[0m $*"; }

# ---- warp-svc (the daemon systemd would normally start for us)
if pgrep -x warp-svc >/dev/null 2>&1; then
  ok "warp-svc already running"
else
  say "starting warp-svc manually (no systemd in Codespaces)..."
  nohup sudo warp-svc >>"$DEST/logs/warp-svc.log" 2>&1 &
  sleep 3
  pgrep -x warp-svc >/dev/null 2>&1 \
    && ok "warp-svc started" \
    || bad "warp-svc did not start — see $DEST/logs/warp-svc.log (missing /dev/net/tun?)"
fi

# ---- tunnel: register once if needed, proxy mode, connect
sw registration new >/dev/null 2>&1 || true
sw mode proxy
sw proxy port 40000
sw connect
for i in $(seq 1 10); do
  sleep 3
  swo status 2>/dev/null | head -1 | grep -q Connected && break
done
swo status 2>/dev/null | head -1 | grep -q Connected \
  && ok "warp tunnel: connected (local proxy, port 40000)" \
  || bad "warp not connected yet — keeper will keep retrying every 45s"

# ---- tor fallback (auto_tor; best-effort, only if installed by setup)
if command -v tor >/dev/null 2>&1; then
  pgrep -x tor >/dev/null 2>&1 || sudo service tor start >/dev/null 2>&1 || true
  pgrep -x privoxy >/dev/null 2>&1 || sudo service privoxy start >/dev/null 2>&1 || true
fi

# ---- keeper (root, like the systemd unit; skips iptables in proxy mode)
if pgrep -f "scripts/warp-keeper.sh" >/dev/null 2>&1; then
  ok "keeper already running"
else
  nohup sudo bash "$DEST/scripts/warp-keeper.sh" >>"$DEST/logs/keeper.out" 2>&1 &
  sleep 1
  pgrep -f "scripts/warp-keeper.sh" >/dev/null 2>&1 \
    && ok "keeper started" \
    || bad "keeper did not start — see $DEST/logs/keeper.out"
fi

# ---- guard (user process; watches the log and rotates the /64)
if pgrep -f "scripts/zen-guard.sh" >/dev/null 2>&1; then
  ok "guard already running"
else
  # The guard's auto-resume shells out to the REAL opencode binary (never the
  # lane shim). Resolve it here (npm-global/nvm locations included) and pass
  # it via env; zen-guard.sh also probes standard locations itself.
  REAL_OC="${OUC_REAL_BIN:-}"
  if [ -z "$REAL_OC" ]; then
    for c in "$HOME/.opencode/bin/opencode" "$(command -v opencode 2>/dev/null)" /usr/local/bin/opencode; do
      if [ -n "$c" ] && [ -x "$c" ] && ! grep -q "zen-lane" "$c" 2>/dev/null; then REAL_OC="$c"; break; fi
    done
  fi
  OUC_REAL_BIN="$REAL_OC" OUC_WARP_BIN="$WARP" nohup bash "$DEST/scripts/zen-guard.sh" >>"$DEST/logs/guard.out" 2>&1 &
  sleep 1
  pgrep -f "scripts/zen-guard.sh" >/dev/null 2>&1 \
    && ok "guard started" \
    || bad "guard did not start — see $DEST/logs/guard.out"
fi

say "done. run: opencode"
