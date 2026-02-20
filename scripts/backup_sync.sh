#!/bin/sh
# Sync backups to OneDrive using rclone

set -e

RCLONE_REMOTE="${RCLONE_REMOTE:-onedrive:重要备份/Vaultwarden}"
LOG_FILE="${LOG_FILE:-/logs/backup_sync.log}"
DATA_DIR="${DATA_DIR:-/data/backup}"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOG_FILE"
}

log "=== Starting rclone sync ==="
log "Source: ${DATA_DIR}"
log "Destination: ${RCLONE_REMOTE}"

# Check if rclone config exists
if [ ! -f "$RCLONE_CONFIG" ]; then
    log "ERROR: rclone config not found at $RCLONE_CONFIG"
    log "Please configure rclone on the host first: rclone config"
    exit 1
fi

# List available remotes for debugging
log "Available remotes:"
rclone listremotes >> "$LOG_FILE" 2>&1

# Sync backups
if rclone sync "$DATA_DIR" "$RCLONE_REMOTE" --transfers 4 --log-level INFO --log-file "$LOG_FILE"; then
    log "=== Sync completed successfully ==="
else
    log "=== Sync failed with exit code $? ==="
    exit 1
fi
