# rustdesk-no-root

Set up a RustDesk virtual XFCE desktop on a shared Linux server **without root**,
and reach it from your own computer through an SSH tunnel.

Everything is installed in your home folder. RustDesk listens only on
`127.0.0.1` on the server, so no firewall changes or extra open ports are needed:
the only way in is your normal SSH login.

## Install

> **Before you start**
> - Only tested on **Debian 13, x86_64**. Other systems may not work.
> - Get permission from your IT administrators before installing remote-access
>   software on a university or company server.
> - To use it you need an **SSH tunnel** from your computer to the server
>   (see [Usage](#usage)).

**Option 1 (safest): download, read, then run**

```
curl -fsSLO https://raw.githubusercontent.com/maurya-ayush/rustdesk-no-root/v1.0/install.sh ; less install.sh ; bash install.sh
```

**Option 2: one-liner**

Piping into `bash` runs the script without you reading it, so you are trusting
this URL and the repository owner.

```
curl -fsSL https://raw.githubusercontent.com/maurya-ayush/rustdesk-no-root/v1.0/install.sh | bash
```

## Requirements

- Linux server, **x86_64**. Tested only on Debian 13.
- An SSH login to the server and a working `systemd --user` session.
- These tools already installed by your administrators: `apt-get`, `dpkg-deb`,
  `sha256sum`, `startxfce4`, `xauth`, `mcookie`, `xdpyinfo`, `xkbcomp`,
  `dbus-run-session`, `systemd-run`, `systemctl`, `ss`, and `curl` or `wget`.
- RustDesk installed on your own computer (<https://rustdesk.com>).

Get permission from your IT administrators before installing remote-access
software on a university or company server.

## What the installer does

1. Checks requirements.
2. Downloads RustDesk 1.5.3 and verifies its SHA-256 checksum.
3. Downloads `xvfb` and `libxdo3` with `apt-get download` (no install, no root).
4. Unpacks everything into `~/.local/opt/rustdesk-remote`.
5. Writes RustDesk settings to `~/.config/rustdesk` with a random password.
6. Installs a control script, `~/.local/opt/rustdesk-remote/remote.sh`.
7. Starts a virtual desktop and the RustDesk server as a user service.

## Usage

Control the desktop on the server:

```
~/.local/opt/rustdesk-remote/remote.sh start|stop|status|info|log
```

`remote.sh info` prints the commands you need. In short:

1. On your computer, open a tunnel and keep it running:
   ```
   ssh -N -L 21119:127.0.0.1:<PORT> <user>@<server>
   ```
2. In the RustDesk client, connect to `127.0.0.1:21119`.
3. Enter the password, which is stored in
   `~/.local/opt/rustdesk-remote/password.txt` on the server.

`<PORT>` is chosen by the installer and shown by `remote.sh info`.

Pass `--no-start` to the installer to set everything up without starting it.

## Uninstall

```
~/.local/opt/rustdesk-remote/remote.sh stop
rm -rf ~/.local/opt/rustdesk-remote ~/.config/rustdesk
```

## Security notes

- The RustDesk password is random and stored with owner-only permissions.
- The server only accepts connections from `127.0.0.1`, so anyone connecting
  must first authenticate over SSH as you.
- Update checks and auto-update are disabled; the pinned version is verified by
  checksum.

## Licence

MIT. See `LICENSE`.
