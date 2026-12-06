# Tunnel Guardian

A small systemd watchdog for a Linux home-lab host that also runs Tailscale. A timer fires every three minutes and runs a oneshot service.

## What it does

- Checks that `tailscaled` and `sshd` are running
- Restarts a service only when `systemctl is-active` reports `inactive` or `failed`
- Enforces a 10-minute cooldown between restarts of the same service
- Appends actions and problems to a local log, using `YYYY-MM-DD HH:MM:SS TZ ...`
- Stays quiet on healthy checks (no log line)
- Does nothing else — no router pings, no link flaps, no restarts of unrelated apps

Set `DRY_RUN=1` to log what a restart would do without performing it.

This repo is an operations helper, not a security product. Keep logs private; they can contain host detail.

## What's in this tree

| Path | Notes |
| --- | --- |
| `linkguard.sh` | The watchdog script. Install it as `/usr/local/bin/linkguard.sh` |
| `systemd/linkguard.timer` | Fires 2 minutes after boot, then every 3 minutes |
| `systemd/linkguard.service` | Oneshot unit that runs `/usr/local/bin/linkguard.sh` |

The unit files are a scrubbed copy of a live install. Host-specific names in the original unit descriptions and filenames were generalized (`linkguard` instead of a host-tagged name; `/usr/local/bin/linkguard.sh` instead of the host-tagged path).

## Paths and environment

The script is meant to be run as root by the oneshot unit. It does not use `$HOME`, because that would be `/root`.

| Variable | Default | Purpose |
| --- | --- | --- |
| `LINKGUARD_LOG` | `$LINKGUARD_LOG_HOME/linkguard.log` | Log file |
| `LINKGUARD_LOG_HOME` | `/home/YOUR_USER` | Parent directory used when `LINKGUARD_LOG` is unset. Change this before install. |
| `LINKGUARD_STATE_DIR` | `/var/lib/linkguard` | Cooldown state (created on the first restart) |
| `LINKGUARD_COOLDOWN_SEC` | `600` | Per-service restart cooldown |
| `DRY_RUN` | `0` | Set to `1` to log a would-be restart and skip it |

Log lines look like:

```
2026-12-05 19:30:00 EST INACTIVE tailscaled (failed)
2026-12-05 19:30:00 EST RESTART tailscaled
2026-12-05 19:30:00 EST COOLDOWN sshd last restart 120s ago
2026-12-05 19:30:00 EST RESTART_FAIL sshd
2026-12-05 19:30:00 EST MISSING sshd LoadState=not-found
```

A missing unit is logged and never restarted. Healthy checks write nothing.

## Install

1. Set `LINKGUARD_LOG_HOME` or `LINKGUARD_LOG` in the script (or in the service unit) to the log owner's home, not `/home/YOUR_USER`.
2. Install the script and units:

```bash
sudo install -m 755 -o root -g root linkguard.sh /usr/local/bin/linkguard.sh
sudo install -m 644 systemd/linkguard.service systemd/linkguard.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now linkguard.timer
```

Do not enable the timer until the script exists at `/usr/local/bin/linkguard.sh`, or the service will fail on each tick.

To test without restarting anything:

```bash
sudo DRY_RUN=1 LINKGUARD_LOG=/tmp/linkguard-dry.log /usr/local/bin/linkguard.sh
```

## License

MIT. See [LICENSE](LICENSE).
