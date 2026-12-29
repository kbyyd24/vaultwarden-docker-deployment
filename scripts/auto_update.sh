#!/bin/sh
# Auto-update vaultwarden to the latest stable release.
#
# Modes:
#   scheduler (default) - runs inside the auto-update container: detects the
#                         host project directory and spawns a helper container
#                         with the host path mounted at the same location, so
#                         relative paths in docker-compose.yml resolve correctly.
#   run                 - runs inside the helper container: checks GitHub,
#                         updates docker-compose.yml, recreates vaultwarden,
#                         health-checks (rolls back on failure) and commits/pushes.

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

version_gt() {
    # exit 0 if $1 > $2 (semver x.y.z)
    awk -v a="$1" -v b="$2" 'BEGIN {
        n = split(a, x, ".")
        m = split(b, y, ".")
        len = (n > m) ? n : m
        for (i = 1; i <= len; i++) {
            xi = x[i] + 0
            yi = y[i] + 0
            if (xi > yi) exit 0
            if (xi < yi) exit 1
        }
        exit 1
    }'
}

health_check() {
    i=0
    while [ "$i" -lt 20 ]; do
        if curl -fsSk --max-time 5 https://vaultwarden:443/alive >/dev/null 2>&1; then
            return 0
        fi
        i=$((i + 1))
        sleep 3
    done
    return 1
}

run_update() {
    COMPOSE_FILE="docker-compose.yml"
    if [ ! -f "$COMPOSE_FILE" ]; then
        log "Error: $COMPOSE_FILE not found in $(pwd)"
        exit 1
    fi

    CURRENT=$(grep -E '^[[:space:]]+image:[[:space:]]+vaultwarden/server:' "$COMPOSE_FILE" \
        | head -n 1 | sed -E 's#.*vaultwarden/server:([^[:space:]]+).*#\1#')
    if ! echo "$CURRENT" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
        log "Error: cannot determine current vaultwarden version (got: '$CURRENT')"
        exit 1
    fi

    LATEST=$(curl -fsSL --max-time 30 \
        https://api.github.com/repos/dani-garcia/vaultwarden/releases/latest \
        | grep -m 1 '"tag_name"' \
        | sed -E 's/.*"tag_name"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')
    if ! echo "$LATEST" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
        log "Error: cannot determine latest vaultwarden version (got: '$LATEST')"
        exit 1
    fi

    if ! version_gt "$LATEST" "$CURRENT"; then
        log "Already up to date: ${CURRENT} (latest stable: ${LATEST})"
        exit 0
    fi

    log "Updating vaultwarden ${CURRENT} -> ${LATEST}"

    if ! docker compose pull vaultwarden; then
        log "Error: failed to pull vaultwarden/server:${LATEST}; nothing changed"
        exit 1
    fi

    cp "$COMPOSE_FILE" /tmp/docker-compose.yml.bak
    sed -E "s#(image:[[:space:]]+vaultwarden/server:)[^[:space:]]+#\1${LATEST}#" /tmp/docker-compose.yml.bak \
        > /tmp/docker-compose.yml.new && mv /tmp/docker-compose.yml.new "$COMPOSE_FILE"

    if ! docker compose up -d vaultwarden || ! health_check; then
        log "Error: vaultwarden ${LATEST} failed to start or pass health check; rolling back to ${CURRENT}"
        cp /tmp/docker-compose.yml.bak "$COMPOSE_FILE"
        docker compose up -d vaultwarden
        exit 1
    fi
    rm -f /tmp/docker-compose.yml.bak

    log "Vaultwarden ${LATEST} is up and healthy"

    if [ -d .git ]; then
        git config --global --add safe.directory "$(pwd)" 2>/dev/null || true
        git add docker-compose.yml
        if git -c user.name="auto-update" -c user.email="auto-update@localhost" \
            commit -m "chore: bump vaultwarden to ${LATEST}"; then
            if GIT_SSH_COMMAND="ssh -o BatchMode=yes" git push; then
                log "Committed and pushed docker-compose.yml"
            else
                log "WARN: git push failed; commit kept locally (check SSH key in AUTO_UPDATE_SSH_DIR)"
            fi
        else
            log "WARN: git commit failed"
        fi
    fi
}

schedule_update() {
    SELF=$(hostname)
    PROJECT=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project"}}' "$SELF" 2>/dev/null || true)
    PROJECT_DIR=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$SELF" 2>/dev/null || true)
    SSH_DIR="${HOST_SSH_DIR:-/root/.ssh}"

    if [ -z "$PROJECT" ] || [ -z "$PROJECT_DIR" ]; then
        log "Error: cannot detect compose project from container labels"
        exit 1
    fi

    log "Checking for vaultwarden updates (project: ${PROJECT}, dir: ${PROJECT_DIR})"

    docker run --rm \
        --network "${PROJECT}_vaultwarden-net" \
        -v /var/run/docker.sock:/var/run/docker.sock \
        -v "${PROJECT_DIR}:${PROJECT_DIR}" \
        -v "${SSH_DIR}:/root/.ssh:ro" \
        -e COMPOSE_PROJECT_NAME="${PROJECT}" \
        -w "${PROJECT_DIR}" \
        alpine:latest \
        sh -c 'apk add --no-cache docker-cli docker-cli-compose curl git openssh-client >/dev/null && sh ./scripts/auto_update.sh run'
}

case "${1:-scheduler}" in
    run) run_update ;;
    scheduler) schedule_update ;;
    *) echo "Usage: $0 [scheduler|run]"; exit 2 ;;
esac
