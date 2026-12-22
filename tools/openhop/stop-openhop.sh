#!/bin/bash
# openhop (Codespaces edition) — stop the background processes.
# Note: plain `opencode` keeps working afterwards through the lane shim,
# but without WARP the proxy port will be dead — remove the shim to go back
# to a direct connection (see README).
set -u

sudo pkill -f "scripts/warp-keeper.sh" >/dev/null 2>&1 || true
pkill -f "scripts/zen-guard.sh" >/dev/null 2>&1 || true
sudo pkill -x warp-svc >/dev/null 2>&1 || true
echo "  openhop background processes stopped"
