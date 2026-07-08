#!/bin/bash
# Process-based healthcheck (works behind VPN/host networking).

log() { echo "[$(date '+%m/%d/%y %H:%M:%S')] $1"; }

[ "${HEALTHCHECK_ENABLED}" = "false" ] && { log "Healthcheck disabled"; exit 0; }

if ! pgrep -x nginx > /dev/null 2>&1; then
    log "Healthcheck failed: NGINX not running"; exit 1
fi
if ! pgrep -x gtk4-broadwayd > /dev/null 2>&1; then
    log "Healthcheck failed: Broadway not running"; exit 1
fi
if ! pgrep -f "varia-py.py" > /dev/null 2>&1; then
    log "Healthcheck failed: Varia not running"; exit 1
fi

log "Healthcheck passed"; exit 0
