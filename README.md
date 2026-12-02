# RustDesk desktop on a university Linux server (no root)

Runs your own XFCE desktop on a Linux server and connects to it with RustDesk through an SSH tunnel, from macOS, Windows or Linux. No root or `sudo` needed.

```
your computer: RustDesk -> 127.0.0.1:21119 ==SSH tunnel==> server: 127.0.0.1:<your port> -> your desktop
```

## Before you start

**Get permission.** This is remote-control software on a shared machine. Check your university's usage rules or ask IT first, and stop it if they don't allow it.

**Tested:** a fresh student account on RPTU's sci-linux1 (Debian 13, x86_64, RustDesk 1.5.3), connecting from a Mac, on 2 December 2026. Windows and Linux clients follow the same steps but haven't been tested yet.

**The server needs** XFCE, systemd user services, `apt` and `wget` or `curl`. The installer checks everything and tells you what's missing.

## Part 1: Install on the server

Log in with `ssh USER@SERVER`, then run **one** of these.

**Download, look, then run (recommended):**

```bash
wget -q -O install.sh https://raw.githubusercontent.com/maurya-ayush/rustdesk-no-root/v1.0.1/install.sh
less install.sh      # press q to exit
bash install.sh
```

**One line:**

```bash
wget -q -O - https://raw.githubusercontent.com/maurya-ayush/rustdesk-no-root/v1.0.1/install.sh | bash
```

Type `-O` with a capital letter O, not a zero. Piping into `bash` means trusting this URL, so prefer the first form if unsure.

If your server has `curl` instead of `wget`, replace `wget -q -O -` with `curl -fsSL`. RPTU's servers have `wget` but not `curl`.

When it finishes, it prints your personal tunnel command, for example:

```
Tunnel (run on your computer, keep it open):
  ssh -N -L 21119:127.0.0.1:21323 USER@SERVER
Then in RustDesk connect to: 127.0.0.1:21119
```

Your port (`21323` here) is chosen automatically so it doesn't clash with other users. You can print this again anytime with:

```bash
~/.local/opt/rustdesk-remote/remote.sh info
```

### What the installer does

1. Checks requirements, and stops if RustDesk settings already exist.
2. Downloads RustDesk 1.5.3 and refuses it if the checksum doesn't match.
3. Downloads `xvfb` and `libxdo3`, which RustDesk needs.
4. Unpacks everything into `~/.local/opt/rustdesk-remote`. Nothing is installed system-wide.
5. Picks a free port and display, and writes settings and a random password.
6. Installs the control script `remote.sh`.
7. Starts your desktop.

The settings turn off RustDesk's public servers and accept connections only from the server itself, which is where your SSH tunnel arrives.

## Part 2: Connect from your computer

### 1. Install the RustDesk client

| Your computer | How |
|---|---|
| Mac | `brew install --cask rustdesk`, or the `.dmg` from the release page: `aarch64` for Apple Silicon, `x86_64` for Intel |
| Windows (64-bit) | `x86_64` `.exe` from the release page |
| Debian or Ubuntu | `.deb` for your processor |
| Other Linux | `.rpm`, AppImage or Flatpak |

Release page: <https://github.com/rustdesk/rustdesk/releases/tag/1.5.3>

You only need the client. Nothing needs setting up on your own computer.

### 2. Open the SSH tunnel

Run the command the installer printed in **Terminal** (macOS, Linux) or **PowerShell** (Windows 10 or 11):

```bash
ssh -N -L 21119:127.0.0.1:YOUR-PORT USER@SERVER
```

After your password it prints nothing and appears to hang. That's normal: keep the window open while you work.

If Windows says `ssh` is not recognised, add **OpenSSH Client** under Optional features in Settings.

### 3. Get your password

In a second window:

```bash
ssh USER@SERVER cat .local/opt/rustdesk-remote/password.txt
```

### 4. Connect

In RustDesk, enter `127.0.0.1:21119` in the remote ID box, click **Connect** and enter the password.

When finished, close RustDesk and press `Ctrl+C` in the tunnel window.

## Everyday use

On the server:

| Command | What it does |
|---|---|
| `~/.local/opt/rustdesk-remote/remote.sh start` | Start your desktop (also needed after a server reboot) |
| `~/.local/opt/rustdesk-remote/remote.sh stop` | Stop it and close everything running in it |
| `~/.local/opt/rustdesk-remote/remote.sh status` | Show whether it is running |
| `~/.local/opt/rustdesk-remote/remote.sh info` | Print your tunnel command again |
| `~/.local/opt/rustdesk-remote/remote.sh log` | Show recent log lines |

Your desktop keeps running after you log out of SSH, so stop it when you won't need it for a while.

## Several servers (sci-linux1, 2, 3)

- The desktop runs on the server where you started it. Your tunnel must point at that same server.
- Your home folder may be shared between servers, so install once. On another server, just run `remote.sh start` there, then `remote.sh info` for its tunnel command.
- Run your desktop on one server at a time.

## Troubleshooting

| Problem | What to try |
|---|---|
| `curl: command not found` (or `Kommando nicht gefunden`) | Use the `wget` commands above |
| `wget: invalid option -- 0` | You typed a zero; it's a capital letter O: `-O` |
| `channel 2: open failed: connect failed: Connection refused` in the tunnel window | Your desktop isn't running on that server. Check the server name, run `remote.sh status`, and start it there |
| `bind ... Address already in use` / `cannot listen to port: 21119` | Something on your computer already uses 21119, often an old tunnel. Close it with `Ctrl+C`, or use another number such as `21120` in the tunnel command and in RustDesk |
| Password rejected | Check you're connecting to your own tunnel. If an old tunnel to another account is open, you may be reaching that account |
| `ssh` times out | Connect to the university VPN and check the server name |
| `RustDesk settings already exist` | You already installed it, or used RustDesk before. See Uninstall |
| Red shield icon next to the address in RustDesk | Expected: there's no RustDesk ID server to verify the server. The SSH tunnel encrypts the connection and verifies the server |
| Errors about ports 21114 or 21116 in the log | Expected, because public servers are turned off |

## Security

- Never share your password or `~/.config/rustdesk`, which holds your private key.
- Other users on the same server can reach your port, so the password is what keeps them out.
- Don't download replacement tools such as a `curl` binary from unknown sources to run the installer. `wget` works.
- Stop the desktop when you're not using it.

## Uninstall

This also deletes any other RustDesk settings and logs in your account.

```bash
~/.local/opt/rustdesk-remote/remote.sh stop
rm -rf ~/.local/opt/rustdesk-remote ~/.config/rustdesk ~/.local/share/logs/RustDesk
```
