#!/bin/bash
# Tunnel Guardian. Invoked as a oneshot by a systemd timer.
# Checks tailscaled and sshd. Restarts a service only when
# `systemctl is-active` reports inactive or failed.
# Per-service 10-minute cooldown, stored in a state file.
# Logs actions and problems, with the timestamp format
# "YYYY-MM-DD HH:MM:SS TZ ...". Healthy checks stay quiet.
# Does not ping, reboot, or touch any other service or app.
#
# Override paths with LINKGUARD_LOG, LINKGUARD_LOG_HOME,
# LINKGUARD_STATE_DIR, LINKGUARD_COOLDOWN_SEC, or DRY_RUN=1
# (logs what a restart would do, and does not restart).
set -u

PATH=/usr/sbin:/usr/bin:/sbin:/bin
export PATH

LOG="${LINKGUARD_LOG:-${LINKGUARD_LOG_HOME:-/home/YOUR_USER}/linkguard.log}"
STATE_DIR="${LINKGUARD_STATE_DIR:-/var/lib/linkguard}"
COOLDOWN_SEC="${LINKGUARD_COOLDOWN_SEC:-600}"
DRY_RUN="${DRY_RUN:-0}"

SERVICES=(tailscaled sshd)

log() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S %Z')" "$*" >>"$LOG"
}

check_service() {
  local svc="$1"
  local load status last now elapsed statefile

  statefile="$STATE_DIR/${svc}.restart"

  load="$(systemctl show --property=LoadState --value "$svc" 2>/dev/null || true)"
  if [[ "$load" != "loaded" ]]; then
    log "MISSING $svc LoadState=${load:-unknown}"
    return 0
  fi

  status="$(systemctl is-active "$svc" 2>/dev/null || true)"
  case "$status" in
    inactive|failed) ;;
    *) return 0 ;;
  esac

  log "INACTIVE $svc ($status)"

  last=0
  if [[ -f "$statefile" ]]; then
    last="$(cat "$statefile" 2>/dev/null || true)"
    [[ "$last" =~ ^[0-9]+$ ]] || last=0
  fi
  now="$(date +%s)"
  elapsed=$((now - last))
  if [[ "$elapsed" -lt "$COOLDOWN_SEC" ]]; then
    log "COOLDOWN $svc last restart ${elapsed}s ago"
    return 0
  fi

  if [[ "$DRY_RUN" == "1" ]]; then
    log "DRY_RUN would restart $svc"
    return 0
  fi

  if systemctl restart "$svc"; then
    mkdir -p "$STATE_DIR"
    printf '%s\n' "$now" >"$statefile"
    log "RESTART $svc"
  else
    log "RESTART_FAIL $svc"
  fi
}

for _svc in "${SERVICES[@]}"; do
  check_service "$_svc"
done

exit 0
