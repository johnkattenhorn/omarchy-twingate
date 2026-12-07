#!/usr/bin/env bash
# Toggle the Twingate system client using passwordless sudo when available,
# falling back to Omarchy's polkit prompt (pkexec) when interactive auth is needed.
set -euo pipefail

action="${1:-}"
case "$action" in
  start | stop) ;;
  *)
    printf 'Usage: %s <start|stop>\n' "${0##*/}" >&2
    exit 2
    ;;
esac

twingate_bin="$(command -v twingate || true)"
if [[ -z $twingate_bin ]]; then
  printf 'Twingate CLI not found. Install it first (e.g. yay -S twingate).\n' >&2
  exit 127
fi

if sudo -n true 2>/dev/null; then
  exec sudo -n "$twingate_bin" "$action"
fi

cmd=("$twingate_bin" "$action")
if [[ $action == "start" ]]; then
  reason="Twingate bar widget wants to connect to your Twingate network"
else
  reason="Twingate bar widget wants to disconnect from your Twingate network"
fi

if command -v omarchy-shell >/dev/null 2>&1; then
  omarchy-shell -q omarchy.polkit expect "${cmd[*]}" "$reason" || true
fi

exec pkexec "${cmd[@]}"
