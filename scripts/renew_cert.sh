#!/bin/sh
# Certificate renewal script - runs daily via cron

set -e

# Add acme.sh to PATH
export PATH=$HOME/.acme.sh:$PATH

LOG_FILE="/logs/cert_renew.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

log "Starting certificate renewal check..."

# Check if acme.sh is installed
if [ ! -f "$HOME/.acme.sh/acme.sh" ]; then
    log "ERROR: acme.sh not found, need to run cert-service first"
    exit 1
fi

# Try to renew certificate
log "Attempting to renew certificate for ${VAULTWARDEN_DOMAIN}..."
~/.acme.sh/acme.sh --renew -d ${VAULTWARDEN_DOMAIN} --dns dns_cf || {
    log "Certificate renewal not needed or failed (this is normal if cert is not near expiration)"
    exit 0
}

# Export certificate for Windows
log "Exporting certificate for Windows..."
openssl x509 -outform der -in /certs/cert.pem -out /certs/vaultwarden.crt

# Display certificate info
log "Certificate renewal process completed!"
openssl x509 -in /certs/cert.pem -noout -subject -dates | tee -a "$LOG_FILE"
