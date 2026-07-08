# varia-brotway

Serves [Varia](https://github.com/giantpinkrobots/varia) (GTK4/libadwaita
download manager) as a browser WebUI over the **Brotway** GTK Broadway fork -
same pattern as `nicotineplus-proper`.

Varia isn't packaged in apt, so it's built from source with Meson (pure Python
install; no compiler). aria2 / ffmpeg / 7zip come from apt; **deno** (yt-dlp's JS
runtime) and the Python libs (`aria2p`, `yt-dlp`, `emoji-country-flag`,
`dbus-next`) are fetched at build. The stock GTK4 + Mesa/LLVM chain is purged so
only the Brotway GTK is used.

## Build & run

```sh
docker build -t varia-brotway .
docker run --rm -p 6565:6565 \
  -v varia-config:/config \
  -v varia-downloads:/downloads \
  varia-brotway
# open http://localhost:6565
```

Prebuilt multi-arch images (amd64 + arm64) are published to GHCR by
`.github/workflows/image.yml` on every push to `main` and on `vN.N.N` tags:

```sh
docker run --rm -p 6565:6565 ghcr.io/<owner>/varia-brotway:latest
```

## Env

| Var | Default | Purpose |
|-----|---------|---------|
| `WEB_UI_PORT` | `6565` | nginx listen port |
| `WEB_UI_USER` / `WEB_UI_PASSWORD` | - | enable HTTP Basic Auth when both set |
| `PUID` / `PGID` | `1000` | uid/gid of the `varia` user |
| `TZ`, `LANG`, `UMASK` | - | timezone / locale / umask |

Config lives in `/config` (`~/.varia/varia.conf`), downloads in `/downloads`.
Tray is off by default (no system tray under Broadway).

## Pins

`BROTWAY_RELEASE`, `GTK_VERSION`, `VARIA_VERSION`, `DENO_VERSION` are `ARG`s in
the Dockerfile - `DENO_VERSION` matches Varia's Flatpak manifest.
