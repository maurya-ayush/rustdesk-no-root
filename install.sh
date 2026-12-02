#!/bin/bash
# Installs RustDesk + a virtual XFCE desktop in your home folder. No root needed.
# Usage: bash install.sh [--no-start]
set -euo pipefail

VERSION=1.5.3
SHA256=81096d2f65fd43352540c351bca15bb0712a2a6f9efa4c95e9fff25cb97b3b81
R=$HOME/.local/opt/rustdesk-remote
C=$HOME/.config/rustdesk

die() { echo "ERROR: $*" >&2; exit 1; }

echo "== 1/7 Checking requirements"
[ "$(uname -m)" = x86_64 ] || die "this installer only supports x86_64 (found $(uname -m))"
missing=""
for c in apt-get dpkg-deb sha256sum startxfce4 xauth mcookie xdpyinfo xkbcomp dbus-run-session systemd-run systemctl ss shuf tr; do
    command -v "$c" >/dev/null 2>&1 || missing="$missing $c"
done
command -v curl >/dev/null 2>&1 || command -v wget >/dev/null 2>&1 || missing="$missing curl-or-wget"
[ -z "$missing" ] || die "missing tools:$missing (ask your administrators)"
systemctl --user show-environment >/dev/null 2>&1 || die "no systemd user session available"
[ ! -e "$C/RustDesk.toml" ] && [ ! -e "$C/RustDesk2.toml" ] || die "RustDesk settings already exist in $C; remove them or use the uninstall steps in README.md"
[ ! -e "$R/root" ] || die "$R already exists; remove it first"

dl() { if command -v curl >/dev/null 2>&1; then curl -fL --retry 3 -o "$2" "$1"; else wget -q -O "$2" "$1"; fi; }
free_port() { local used p; used=$(ss -Htln | awk '{print $4}'); for p in $(shuf -i 21118-21999); do grep -qE ":$p\$" <<<"$used" || { echo "$p"; return; }; done; die "no free port"; }
free_disp() { for n in $(shuf -i 60-199); do [ -e /tmp/.X11-unix/X$n ] || [ -e /tmp/.X$n-lock ] || { echo "$n"; return; }; done; die "no free display"; }

echo "== 2/7 Downloading RustDesk $VERSION"
mkdir -p "$R/root"
D=$(mktemp -d)
trap 'rm -rf "$D"' EXIT
dl "https://github.com/rustdesk/rustdesk/releases/download/$VERSION/rustdesk-$VERSION-x86_64.deb" "$D/rustdesk.deb"
echo "$SHA256  $D/rustdesk.deb" | sha256sum -c - >/dev/null || die "checksum mismatch, download refused"

echo "== 3/7 Downloading xvfb and libxdo3"
( cd "$D" && apt-get download xvfb libxdo3 >/dev/null ) || die "apt-get download failed"

echo "== 4/7 Unpacking into $R"
for f in "$D"/*.deb; do dpkg-deb -x "$f" "$R/root"; done
LIBS=$R/root/usr/lib/x86_64-linux-gnu:$R/root/usr/share/rustdesk/lib
if LD_LIBRARY_PATH=$LIBS ldd "$R/root/usr/bin/Xvfb" "$R/root/usr/share/rustdesk/rustdesk" "$R/root/usr/share/rustdesk/lib/librustdesk.so" 2>&1 | grep -q 'not found'; then
    LD_LIBRARY_PATH=$LIBS ldd "$R/root/usr/bin/Xvfb" "$R/root/usr/share/rustdesk/rustdesk" "$R/root/usr/share/rustdesk/lib/librustdesk.so" 2>&1 | grep 'not found' >&2
    die "libraries missing (listed above)"
fi

echo "== 5/7 Writing settings"
umask 077
PORT=$(free_port); NUM=$(free_disp)
mkdir -p "$C"
PW=$(head -c 48 /dev/urandom | base64 | tr -dc 'A-Za-z0-9'); PW=${PW:0:20}
[ ${#PW} -eq 20 ] || die "could not generate a password"
printf "password = '%s'\n" "$PW" > "$C/RustDesk.toml"
printf '%s\n' "$PW" > "$R/password.txt"
printf 'PORT=%s\nNUM=%s\n' "$PORT" "$NUM" > "$R/env"
cat > "$C/RustDesk2.toml" <<CONF
[options]
custom-rendezvous-server = '127.0.0.1'
relay-server = '127.0.0.1'
direct-server = 'Y'
direct-access-port = '$PORT'
whitelist = '127.0.0.1'
verification-method = 'use-permanent-password'
approve-mode = 'password'
enable-lan-discovery = 'N'
enable-check-update = 'N'
allow-auto-update = 'N'
CONF

echo "== 6/7 Installing control script: $R/remote.sh"
cat > "$R/remote.sh" <<'EOS'
#!/bin/bash
# Virtual XFCE desktop shared by RustDesk. Usage: remote.sh start|stop|status|info|log
UNIT=rustdesk-remote
R=$HOME/.local/opt/rustdesk-remote
C=$HOME/.config/rustdesk
. "$R/env"

port_free() { ! ss -Htln | awk '{print $4}' | grep -qE ":$1\$"; }
disp_free() { [ ! -e /tmp/.X11-unix/X$1 ] && [ ! -e /tmp/.X$1-lock ]; }

run() {
    umask 077
    export XAUTHORITY=$R/Xauthority DISPLAY=:$NUM
    export XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=XFCE
    unset WAYLAND_DISPLAY
    rm -f "$XAUTHORITY"
    xauth -q add "$DISPLAY" . "$(mcookie)"
    "$R/root/usr/bin/Xvfb" "$DISPLAY" -screen 0 1920x1080x24 -nolisten tcp -auth "$XAUTHORITY" &
    for _ in $(seq 50); do xdpyinfo >/dev/null 2>&1 && break; sleep 0.2; done
    xdpyinfo >/dev/null || exit 1
    exec dbus-run-session -- bash -c '
        startxfce4 &
        sleep 3
        LD_LIBRARY_PATH="$1/root/usr/lib/x86_64-linux-gnu:$1/root/usr/share/rustdesk/lib" \
            exec "$1/root/usr/share/rustdesk/rustdesk" --server' _ "$R"
}

info() {
    echo "Tunnel (run on your computer, keep it open):"
    echo "  ssh -N -L 21119:127.0.0.1:$PORT $USER@$(hostname -f)"
    echo "Then in RustDesk connect to: 127.0.0.1:21119"
    echo "Password: ssh $USER@$(hostname -f) cat .local/opt/rustdesk-remote/password.txt"
}

start() {
    if systemctl --user is-active --quiet $UNIT; then echo "already running"; info; return; fi
    # the home folder may be shared between servers: re-check that port and display are free here
    if ! port_free "$PORT"; then
        PORT=$(for p in $(shuf -i 21118-21999); do port_free $p && { echo $p; break; }; done)
        sed -i "s/^direct-access-port = .*/direct-access-port = '$PORT'/" "$C/RustDesk2.toml"
    fi
    if ! disp_free "$NUM"; then
        NUM=$(for n in $(shuf -i 60-199); do disp_free $n && { echo $n; break; }; done)
    fi
    printf 'PORT=%s\nNUM=%s\n' "$PORT" "$NUM" > "$R/env"
    systemd-run --user --collect --unit=$UNIT "$(readlink -f "$0")" run
    sleep 15
    systemctl --user is-active --quiet $UNIT && info || echo "failed to start; see: $0 log"
}

case ${1:-} in
    start)  start ;;
    run)    run ;;
    stop)   systemctl --user stop $UNIT ;;
    status) systemctl --user status $UNIT --no-pager; ss -tln | grep ":$PORT " ;;
    info)   info ;;
    log)    tail -n 60 "$HOME"/.local/share/logs/RustDesk/server/rustdesk_rCURRENT.log ;;
    *)      echo "usage: $0 start|stop|status|info|log"; exit 1 ;;
esac
EOS
chmod 700 "$R/remote.sh"

echo "== 7/7 Starting"
if [ "${1:-}" = "--no-start" ]; then
    echo "Skipped (--no-start). Start later with: $R/remote.sh start"
else
    "$R/remote.sh" start
fi
echo "Done. Control it with: $R/remote.sh start|stop|status|info|log"
