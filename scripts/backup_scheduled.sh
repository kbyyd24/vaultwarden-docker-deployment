#!/bin/sh
# Scheduled backup: Weekly backup

set -e

# Set default values if not set
DATA_DIR="${DATA_DIR:-/data}"
BACKUP_DIR="${BACKUP_DIR:-/backup}"
BACKUP_SCHEDULED_RETENTION="${BACKUP_SCHEDULED_RETENTION:-5}"
BACKUP_LOG="${BACKUP_LOG:-/logs/backup_scheduled.log}"

BACKUP_PREFIX="scheduled"
DB_FILE="${DATA_DIR}/db.sqlite3"

# Create log file if not exists
mkdir -p "$(dirname "$BACKUP_LOG")"
touch "$BACKUP_LOG"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$BACKUP_LOG"
}

log "Scheduled backup started (retention: ${BACKUP_SCHEDULED_RETENTION})"

# Check if database exists
if [ ! -f "$DB_FILE" ]; then
    log "Error: Database file not found: ${DB_FILE}"
    exit 1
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
log "Cleaning old backups (keeping ${BACKUP_SCHEDULED_RETENTION})..."
cd "$BACKUP_DIR"
ls -t ${BACKUP_PREFIX}_vaultwarden_*.tar.gz 2>/dev/null | tail -n +$((BACKUP_SCHEDULED_RETENTION + 1)) | xargs rm -f 2>/dev/null || true

REMAINING=$(ls ${BACKUP_PREFIX}_vaultwarden_*.tar.gz 2>/dev/null | wc -l)
log "Backup cleanup complete (${REMAINING} files remaining)"

log "Scheduled backup finished"
