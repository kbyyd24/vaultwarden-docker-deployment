# Vaultwarden + Docker Compose

Complete Docker Compose configuration for Vaultwarden (self-hosted Bitwarden) with:

- ✅ Auto HTTPS (Let's Encrypt + Cloudflare DNS)
- ✅ Hybrid backup strategy (watch + scheduled)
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
| `BACKUP_DIR` | Backup directory | /path/to/backup |

### 2. DNS Configuration

Add A record in Cloudflare:

```
vault.example.com → your server IP
```

### 3. Start Services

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
| `backup-watch` | Watch backup - triggers 5 minutes after database changes |
| `backup-scheduled` | Scheduled backup - runs weekly at 2 AM Sunday |

---

## Backup Strategy

### Watch Backup
- **Trigger**: Database file modification
- **Debounce**: 5 minutes (configurable)
- **Min Interval**: 1 hour
- **Retention**: 15 files (configurable)

### Scheduled Backup
- **Schedule**: Every Sunday at 2 AM
- **Retention**: 5 files (configurable, ~5 weeks history)

---

## Configuration

All options are in `.env`:

### Backup Configuration
```bash
BACKUP_WATCH_RETENTION=15      # Watch backup retention count
BACKUP_SCHEDULED_RETENTION=5   # Scheduled backup retention count
BACKUP_WATCH_DEBOUNCE=300       # Debounce time in seconds
```

### Port Configuration
```bash
VAULTWARDEN_HTTP_PORT=8080
VAULTWARDEN_HTTPS_PORT=8443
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
docker logs backup-scheduled

# View backup logs
cat logs/backup_watch.log
cat logs/backup_scheduled.log

# Restart cert service (re-request certificate)
docker compose restart cert-service
```

---

## Directory Structure

```
vaultwarden/
├── .env                # Sensitive config (not committed)
├── .env.sample         # Config template (committed)
├── docker-compose.yml  # Service orchestration
├── certs/             # Certificate directory (not committed)
├── data/              # Data directory (not committed)
├── logs/              # Log directory (not committed)
└── scripts/
    ├── gen_cert.sh            # Certificate generation
    ├── backup_watch.sh        # Watch backup
    └── backup_scheduled.sh    # Scheduled backup
```

---

## Troubleshooting

### Certificate Request Failed
1. Check DNS A record is configured correctly
2. Check Cloudflare API Token permissions (Zone DNS Edit required)
3. Check logs: `docker logs cert-service`

### Backup Failed
1. Check backup directory is writable
2. Check OneDrive sync status (if using)
3. Check logs: `cat logs/backup_watch.log`

### Cannot Access HTTPS
1. Check firewall allows port 8443
2. Check certificate is valid: `docker logs vaultwarden`

---

## Security Recommendations

1. Regularly check backups are working
2. Regularly update vaultwarden: `docker compose pull && docker compose up -d`
3. Use minimum permission for Cloudflare API Token
4. Set proper permissions on `.env`: `chmod 600 .env`

---

## License

MIT License
