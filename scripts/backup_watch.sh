#!/bin/sh
# Watch-based backup: Monitor database changes and backup after debounce period

set -e

# Set default values if not set
DATA_DIR="${DATA_DIR:-/data}"
BACKUP_DIR="${BACKUP_DIR:-/backup}"
BACKUP_WATCH_RETENTION="${BACKUP_WATCH_RETENTION:-15}"
BACKUP_WATCH_DEBOUNCE="${BACKUP_WATCH_DEBOUNCE:-300}"
BACKUP_LOG="${BACKUP_LOG:-/logs/backup_watch.log}"

DB_FILE="${DATA_DIR}/db.sqlite3"
BACKUP_PREFIX="watch"
LAST_BACKUP_TIME=0

# Create log file if not exists
mkdir -p "$(dirname "$BACKUP_LOG")"
touch "$BACKUP_LOG"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$BACKUP_LOG"
}

# Install inotify-tools for file watching
apk add --no-cache inotify-tools > /dev/null 2>&1

# Initial check
if [ ! -f "$DB_FILE" ]; then
    log "Waiting for database file to be created..."
    while [ ! -f "$DB_FILE" ]; do
        sleep 5
    done
fi

log "Watch backup service started (debounce: ${BACKUP_WATCH_DEBOUNCE}s, retention: ${BACKUP_WATCH_RETENTION})"

while true; do
    # Wait for file modify event
    inotifywait -e modify "$DB_FILE" > /dev/null 2>&1

    log "Database change detected, waiting ${BACKUP_WATCH_DEBOUNCE}s for stabilization..."

    # Wait for debounce period
    sleep "$BACKUP_WATCH_DEBOUNCE"

    # Check if file was modified during debounce
    MTIME=$(stat -c %Y "$DB_FILE" 2>/dev/null || stat -f %m "$DB_FILE" 2>/dev/null)
    NOW=$(date +%s)
    TIME_SINCE_MOD=$((NOW - MTIME))

    if [ "$TIME_SINCE_MOD" -lt "$BACKUP_WATCH_DEBOUNCE" ]; then
        log "File modified during debounce, waiting again..."
        continue
    fi

    # Check if enough time passed since last backup (avoid frequent backups)
    TIME_SINCE_BACKUP=$((NOW - LAST_BACKUP_TIME))
    if [ "$TIME_SINCE_BACKUP" -lt 3600 ]; then
        log "Skipping backup - too soon since last backup (${TIME_SINCE_BACKUP}s ago)"
        continue
    fi

    # Perform backup
    DATE=$(date +%Y%m%d_%H%M%S)
    BACKUP_FILE="${BACKUP_DIR}/${BACKUP_PREFIX}_vaultwarden_${DATE}.tar.gz"

    log "Starting backup to ${BACKUP_FILE}..."

    # Backup database, key, and attachments (if exists)
    tar -czf "$BACKUP_FILE" -C "$DATA_DIR" \
        db.sqlite3 \
        rsa_key.pem \
        attachments 2>/dev/null || true

    BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
    log "Backup completed (${BACKUP_SIZE})"

    # Clean old backups
    log "Cleaning old backups (keeping ${BACKUP_WATCH_RETENTION})..."
    cd "$BACKUP_DIR"
    ls -t ${BACKUP_PREFIX}_vaultwarden_*.tar.gz 2>/dev/null | tail -n +$((BACKUP_WATCH_RETENTION + 1)) | xargs rm -f 2>/dev/null || true

    REMAINING=$(ls ${BACKUP_PREFIX}_vaultwarden_*.tar.gz 2>/dev/null | wc -l)
    log "Backup cleanup complete (${REMAINING} files remaining)"

    LAST_BACKUP_TIME=$NOW
done
