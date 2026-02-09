#!/bin/sh
# Generate Let's Encrypt certificate using acme.sh and Cloudflare DNS

set -e

# Check required environment variables
if [ -z "$CF_Token" ] || [ -z "$CF_Email" ] || [ -z "$VAULTWARDEN_DOMAIN" ]; then
    echo "Error: Required environment variables not set (CF_Token, CF_Email, VAULTWARDEN_DOMAIN)"
    exit 1
fi

# Install acme.sh
echo "[INFO] Installing acme.sh..."
curl https://get.acme.sh | sh -s email=${CF_Email}

# Add acme.sh to PATH
export PATH=$HOME/.acme.sh:$PATH

# Issue certificate using Cloudflare DNS API
echo "[INFO] Issuing certificate for ${VAULTWARDEN_DOMAIN}..."
~/.acme.sh/acme.sh --issue -d ${VAULTWARDEN_DOMAIN} --dns dns_cf \
    --cert-file /certs/cert.pem \
    --key-file /certs/key.pem \
    --fullchain-file /certs/fullchain.pem \
    --force || {
    echo "[ERROR] Failed to issue certificate"
    exit 1
}

# Export certificate for Windows (DER format)
echo "[INFO] Exporting certificate for Windows..."
openssl x509 -outform der -in /certs/cert.pem -out /certs/vaultwarden.crt

# Set up auto-renewal
echo "[INFO] Setting up auto-renewal..."
~/.acme.sh/acme.sh --install-cert -d ${VAULTWARDEN_DOMAIN} \
    --cert-file /certs/cert.pem \
    --key-file /certs/key.pem \
    --fullchain-file /certs/fullchain.pem \
    --renew-hook "openssl x509 -outform der -in /certs/cert.pem -out /certs/vaultwarden.crt"

# Display certificate info
echo "[INFO] Certificate issued successfully!"
openssl x509 -in /certs/cert.pem -noout -subject -dates

# Save certificate info
echo "DOMAIN=${VAULTWARDEN_DOMAIN}" > /certs/cert_info.txt
echo "CERT_FILE=/certs/cert.pem" >> /certs/cert_info.txt
echo "KEY_FILE=/certs/key.pem" >> /certs/cert_info.txt
echo "CRT_FILE=/certs/vaultwarden.crt" >> /certs/cert_info.txt
echo "ISSUED=$(date +%Y-%m-%d)" >> /certs/cert_info.txt

echo "[INFO] Certificate generation complete!"
