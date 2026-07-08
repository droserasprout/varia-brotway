FROM ubuntu:26.04
ARG DEBIAN_FRONTEND=noninteractive

# Pins
ARG BROTWAY_RELEASE=v3.1.3
ARG GTK_VERSION=4.22.4
ARG VARIA_VERSION=v2026.3.27
ARG DENO_VERSION=v2.6.4

# Runtime environment
ENV PUID=1000 \
    PGID=1000 \
    WEB_UI_PORT=6565 \
    GDK_BACKEND=broadway \
    BROADWAY_DISPLAY=:5 \
    NO_AT_BRIDGE=1 \
    HOME=/home/varia \
    LD_LIBRARY_PATH=/usr/lib/gtk4-brotway

EXPOSE ${WEB_UI_PORT}

# --- Base: runtime + build deps, user, Brotway GTK ----------------------------
# Everything apt is installed here while the dep graph is still healthy. The
# stock-GTK purge deliberately breaks that graph, so it must be the LAST apt/dpkg
# step of the whole build (see the Varia stage) - apt refuses to resolve any
# install once packages are force-removed.
RUN apt-get update && apt-get install -y --no-install-recommends \
# GTK4 / libadwaita / Python bindings
    gir1.2-gtk-4.0 \
    gir1.2-adw-1 \
    python3-gi \
    python3-gi-cairo \
    python3-requests \
    python3-pip \
# Varia download/media backends (varia's launcher finds these on PATH)
    aria2 \
    ffmpeg \
    7zip \
# Build Varia from source (Meson; pure Python install, no compiler)
    git \
    meson \
    ninja-build \
    desktop-file-utils \
    gtk-update-icon-cache \
    libglib2.0-bin \
# WebUI plumbing
    nginx-light \
    dbus-x11 \
    apache2-utils \
# Misc runtime
    ca-certificates \
    fonts-noto-color-emoji \
    librsvg2-common \
    gettext \
    tzdata \
    locales \
    wget \
    curl \
    unzip \
# Create the varia user, dropping ubuntu's default 1000:1000 claimant
    && userdel -r ubuntu \
    && groupadd -g ${PGID} varia \
    && useradd -u ${PUID} -g ${PGID} -m -s /bin/bash varia \
    && mkdir -p /home/varia/.varia /home/varia/Downloads /home/varia/.cache \
    && ln -s /home/varia/.varia /config \
    && ln -s /home/varia/Downloads /downloads \
    && chown -R varia:varia /home/varia \
# Install the Brotway (Broadway-fork) GTK deb for this arch
    && set -eux \
    && arch="$(dpkg --print-architecture)" \
    && deb="gtk4-brotway_${GTK_VERSION}-${BROTWAY_RELEASE#v}_${arch}.deb" \
    && url="https://github.com/droserasprout/gtk-brotway/releases/download/${BROTWAY_RELEASE}/${deb}" \
    && wget -O "/tmp/${deb}" "${url}" \
    && apt-get install -y --no-install-recommends "/tmp/${deb}" \
    && rm -f "/tmp/${deb}"

# --- Deno (yt-dlp JS runtime; matches varia's Flatpak pin) ---------------------
RUN set -eux \
    && arch="$(dpkg --print-architecture)" \
    && case "$arch" in \
    amd64) dtarget="x86_64-unknown-linux-gnu" ;; \
    arm64) dtarget="aarch64-unknown-linux-gnu" ;; \
    *) echo "unsupported arch: $arch" >&2; exit 1 ;; \
    esac \
    && wget -O /tmp/deno.zip \
    "https://github.com/denoland/deno/releases/download/${DENO_VERSION}/deno-${dtarget}.zip" \
# /usr/bin so varia's launcher finds it alongside aria2c/ffmpeg/7z
    && unzip /tmp/deno.zip -d /usr/bin \
    && chmod 755 /usr/bin/deno \
    && rm /tmp/deno.zip

# --- Python deps not packaged in apt ------------------------------------------
# aria2p pulls in its own requests/websocket deps.
RUN pip install --no-cache-dir --break-system-packages \
    aria2p \
    yt-dlp \
    emoji-country-flag \
    dbus-next

# --- Build + install Varia, then strip build tools & stock GTK ----------------
# This is the last apt/dpkg stage: build Varia, drop the build-only toolchain
# (apt, healthy graph), then force-purge the stock GTK4 + GL/Mesa/LLVM chain.
# Brotway ships its own copies under /usr/lib/gtk4-brotway (loaded via
# LD_LIBRARY_PATH); the stock ones are pulled in transitively but unused. dpkg
# --force-depends avoids cascading removal of gir1.2-gtk-4.0 / libadwaita.
RUN set -eux \
    && git clone --depth 1 --branch "${VARIA_VERSION}" \
    https://github.com/giantpinkrobots/varia.git /tmp/varia \
    && cd /tmp/varia \
    && meson setup _build --prefix=/usr --libdir=lib \
    && meson install -C _build \
# Drop the heavy build-only tools. NO --auto-remove: it cascades and rips out
# the whole GTK stack (gtk4-brotway, gir1.2-gtk-4.0, libadwaita). Purge only
# these named packages, which nothing at runtime depends on.
    && apt-get purge -y git meson ninja-build \
# Force-purge stock GTK4 + its GL/Mesa/LLVM chain - MUST be last (breaks apt)
    && dpkg --purge --force-depends \
    libgtk-4-1 \
    libgtk-4-bin \
    libgstreamer-gl1.0-0 \
    libgl1 \
    libglx0 \
    libegl1 \
    libgbm1 \
    libgl1-mesa-dri \
    libegl-mesa0 \
    libglx-mesa0 \
    mesa-libgallium \
    libllvm21 \
    && rm -rf /tmp/varia /var/lib/apt/lists/* /var/cache/apt/archives/*.deb

# --- Entrypoint / WebUI glue --------------------------------------------------
COPY default /etc/nginx/sites-available/default
COPY init.sh /usr/local/bin/init.sh
COPY launch.sh /usr/local/bin/launch.sh
COPY healthcheck.sh /usr/local/bin/healthcheck.sh
RUN chmod +x /usr/local/bin/init.sh /usr/local/bin/launch.sh /usr/local/bin/healthcheck.sh

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD ["/usr/local/bin/healthcheck.sh"]

CMD ["init.sh"]
