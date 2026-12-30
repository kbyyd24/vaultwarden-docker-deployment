# Vaultwarden + Docker Compose

[![License: MITNC-1.1](https://img.shields.io/badge/License-MITNC--1.1-red.svg)](https://github.com/the-shop/mitnc/blob/v1.1/LICENSE)

Complete Docker Compose configuration for Vaultwarden (self-hosted Bitwarden) with:

- ✅ Auto HTTPS (Let's Encrypt + Cloudflare DNS)
- ✅ Hybrid backup strategy (watch + scheduled + cloud sync)
- ✅ Data persistence
- ✅ Fully configurable, Git-friendly

---

## Quick Start

### 1. Configure Environment Variables

```bash
cp .env.sample .env
```

Edit `.env` and fill in:

| Variable | Description | Example |
|----------|-------------|---------|
| `CF_Token` | Cloudflare API Token | Get from [Cloudflare Dashboard](https://dash.cloudflare.com/profile/api-tokens) |
| `CF_Email` | Cloudflare email | your@email.com |
| `VAULTWARDEN_DOMAIN` | Domain | vault.example.com |

### 2. Setup Rclone (Optional - for cloud backup)

To enable cloud backup sync, configure rclone:

```bash
rclone config
```

Follow the prompts to create a remote. After configuring, update `.env` with the remote name and destination.

### 3. DNS Configuration

Add A record in Cloudflare:

```
vault.example.com → your server IP
```

### 4. Start Services

```bash
docker compose up -d
```

First run will automatically request Let's Encrypt certificate.

---

## Services

| Service | Description |
|---------|-------------|
| `vaultwarden` | Password manager service |
| `cert-service` | Certificate generation (runs once at startup) |
| `cert-renew` | Certificate renewal (scheduled) |
| `backup-watch` | Watch backup - triggers after database changes |
| `backup-scheduled` | Scheduled backup (weekly) |
| `backup-sync` | Cloud sync (scheduled, requires rclone configured) |
| `auto-update` | Automatic vaultwarden upgrade (daily 04:00 check for latest stable) |

---

## Auto Update

The `auto-update` service runs `scripts/auto_update.sh` daily at 04:00:

1. Queries the latest stable vaultwarden tag on GitHub and compares it with the tag in `docker-compose.yml`;
2. If newer, pulls the image first (`docker compose pull vaultwarden`), then updates the tag in `docker-compose.yml`;
3. Recreates only vaultwarden (`docker compose up -d vaultwarden`);
4. Runs an `/alive` health check and rolls back to the previous version on failure;
5. On success, automatically runs `git commit` and `git push` (requires a push-capable SSH key in host `~/.ssh`).

Log: `logs/auto_update.log`. Trigger a check manually:

```bash
docker exec auto-update sh /scripts/auto_update.sh
```

Notes:
- `auto-update` mounts `/var/run/docker.sock` (root-equivalent host access); use only in a trusted personal setup;
- If the repo was cloned by a non-root user, set `AUTO_UPDATE_SSH_DIR=/home/<user>/.ssh` in `.env`.

---

## Backup Strategy

### Three-Tier Backup System

```
vaultwarden data → Local backup (./backups)
                        ↓
                    Cloud sync (rclone)
                        ↓
                   Cloud Storage
```

### Watch Backup
- **Trigger**: Database file modification
- **Debounce**: Configurable
- **Min Interval**: Configurable
- **Retention**: Configurable

### Scheduled Backup
- **Schedule**: Weekly
- **Retention**: Configurable

### Cloud Sync
- **Schedule**: Periodic
- **Destination**: Configured via `RCLONE_REMOTE` in `.env`
- **Requirement**: Rclone configured on host

**Benefits**:
- **Reliability**: Local backup always available, independent of network
- **Redundancy**: Dual protection (local + cloud)
- **Stability**: No dependency on FUSE mounts or system-specific paths

---

## Configuration

All options are in `.env`:

### Backup Configuration
```bash
BACKUP_WATCH_RETENTION=15      # Watch backup retention count
BACKUP_SCHEDULED_RETENTION=5   # Scheduled backup retention count
BACKUP_WATCH_DEBOUNCE=300       # Debounce time in seconds
```

### Rclone Configuration
```bash
RCLONE_REMOTE=remote_name:xxx  # Cloud destination
RCLONE_CONFIG_HOST=~/.config/rclone        # Rclone config directory
```

### Port Configuration
```bash
VAULTWARDEN_HTTP_PORT=8080
VAULTWARDEN_HTTPS_PORT=8443
```

### Auto Update Configuration
```bash
AUTO_UPDATE_SSH_DIR=/root/.ssh   # SSH dir used for git push (change if cloned by non-root user)
```

---

## Common Commands

```bash
# Start all services
docker compose up -d

# Stop all services
docker compose down

# View logs
docker logs vaultwarden
docker logs backup-watch
docker logs backup-sync

# View backup logs
cat logs/backup_watch.log
cat logs/backup_scheduled.log
cat logs/backup_sync.log

# View auto update log / trigger a check manually
cat logs/auto_update.log
docker exec auto-update sh /scripts/auto_update.sh

# Restart cert service (re-request certificate)
docker compose restart cert-service

# Test rclone configuration
docker exec backup-sync rclone listremotes
```

---

## Directory Structure

```
vaultwarden/
├── .env                # Sensitive config (not committed)
├── .env.sample         # Config template (committed)
├── docker-compose.yml  # Service orchestration
├── backups/            # Local backup directory (not committed)
├── certs/              # Certificate directory (not committed)
├── data/               # Data directory (not committed)
├── logs/               # Log directory (not committed)
└── scripts/
    ├── gen_cert.sh            # Certificate generation
    ├── backup_watch.sh        # Watch backup
    ├── backup_scheduled.sh    # Scheduled backup
    ├── backup_sync.sh        # Cloud sync
    └── auto_update.sh        # Auto update
```

---

## Troubleshooting

### Certificate Request Failed
1. Check DNS A record is configured correctly
2. Check Cloudflare API Token permissions (Zone DNS Edit required)
3. Check logs: `docker logs cert-service`

### Backup Failed
1. Check backup directory is writable
2. Check rclone configuration: `docker exec backup-sync rclone listremotes`
3. View logs: `cat logs/backup_watch.log` or `cat logs/backup_sync.log`

### Cloud Sync Not Working
1. Ensure rclone is configured: `rclone config` on host
2. Check `RCLONE_CONFIG_HOST` in `.env` is correct
3. Verify remote is accessible: `docker exec backup-sync rclone ls <remote>`

### Cannot Access HTTPS
1. Check firewall allows configured HTTPS port
2. Check certificate is valid: `docker logs vaultwarden`

---

## Security Recommendations

1. Regularly check backups are working
2. `auto-update` tracks stable releases automatically; check `cat logs/auto_update.log` to review upgrades
3. Use minimum permission for Cloudflare API Token
4. Set proper permissions on `.env`: `chmod 600 .env`
5. Never commit `.env`, `certs/`, `data/`, or `backups/` to Git

---

## License

[MIT + No Capture License (MITNC-1.1)](LICENSE) — source-available, not OSI open source. MIT-style rights for everyone except Excluded Parties (see Section 2 of the license).
