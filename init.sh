#!/bin/bash
# Root-side entrypoint: nginx, timezone/locale, uid/gid remap, then drop to the
# varia user and hand off to launch.sh.

log() { echo "[$(date '+%m/%d/%y %H:%M:%S')] $1"; }

# NGINX: set the WebUI port
sed -i "s/__PORT__/${WEB_UI_PORT:-6565}/g" /etc/nginx/sites-available/default

# Optional HTTP Basic Auth
if [ "$WEB_UI_USER" ] && [ "$WEB_UI_PASSWORD" ]; then
    log "Enabling HTTP Basic Authentication..."
    htpasswd -bc /etc/nginx/.htpasswd "$WEB_UI_USER" "$WEB_UI_PASSWORD"
    sed -i 's/# auth/auth/g' /etc/nginx/sites-available/default
fi

log "Starting NGINX..."
nginx > >(while IFS= read -r line; do log "$line"; done) 2>&1 &

# UID/GID remap
PUID=${PUID:-1000}
PGID=${PGID:-1000}
if [ "$PUID" != "1000" ]; then log "Setting varia UID to $PUID"; usermod -o -u "$PUID" varia; fi
if [ "$PGID" != "1000" ]; then log "Setting varia GID to $PGID"; groupmod -o -g "$PGID" varia; fi

log "Ensuring ownership of config/data..."
chown -R varia:varia /home/varia 2>/dev/null || true

# Broadway socket needs a world-traversable cache dir
mkdir -p /home/varia/.cache
chown varia:varia /home/varia/.cache
chmod 755 /home/varia/.cache

# Timezone
if [ -n "${TZ}" ] && [ -f "/usr/share/zoneinfo/${TZ}" ]; then
    ln -sf "/usr/share/zoneinfo/${TZ}" /etc/localtime
    echo "${TZ}" > /etc/timezone
    log "Timezone set to ${TZ}"
fi

# Locale
if [ -n "${LANG}" ]; then
    echo "${LANG} UTF-8" >> /etc/locale.gen
    if locale-gen "${LANG}" > /tmp/locale_gen.log 2>&1; then
        echo -e "LANG=${LANG}\nLC_ALL=${LANG}\nLANGUAGE=${LANG}" > /etc/environment
    else
        log "Failed to generate locale ${LANG}"
    fi
fi

# Session bus (varia uses dbus-next for notifications / login1)
eval "$(dbus-launch --sh-syntax)"
export DBUS_SESSION_BUS_ADDRESS DBUS_SESSION_BUS_PID

exec env HOME="/home/varia" su --preserve-environment varia -c "/usr/local/bin/launch.sh"
