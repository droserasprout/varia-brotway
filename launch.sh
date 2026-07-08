#!/bin/bash
# User-side launcher: Broadway daemon + Varia.

log() { echo "[$(date '+%m/%d/%y %H:%M:%S')] $1"; }

if [ -n "${UMASK}" ]; then umask "${UMASK}"; else umask 022; fi

mkdir -p /home/varia/.varia /home/varia/Downloads

# Broadway socket must be group/other readable regardless of UMASK
orig_umask=$(umask); umask 022
log "Starting Broadway daemon on ${BROADWAY_DISPLAY}..."
/usr/lib/gtk4-brotway/gtk4-broadwayd "${BROADWAY_DISPLAY}" \
    > >(while IFS= read -r line; do log "$line"; done) 2>&1 &
sleep 1
umask "$orig_umask"

# Per-user session bus
eval "$(dbus-launch --sh-syntax)"
export DBUS_SESSION_BUS_ADDRESS DBUS_SESSION_BUS_PID

log "Starting Varia..."
exec varia "$@"
