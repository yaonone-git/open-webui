FROM cloudflare/cloudflared:latest AS cloudflared

FROM looplj/axonhub:v1.0.0-rc.6

USER root

RUN apk update && \
    apk upgrade zlib && \
    apk add --no-cache tini && \
    rm -rf /var/cache/apk/*

COPY --from=cloudflared \
    /usr/local/bin/cloudflared \
    /usr/local/bin/cloudflared

RUN printf '%s\n' \
    '#!/bin/sh' \
    'set -u' \
    '' \
    'APP_PID=""' \
    'TUNNEL_PID=""' \
    '' \
    'cleanup() {' \
    '    trap - INT TERM EXIT' \
    '' \
    '    for pid in "$APP_PID" "$TUNNEL_PID"; do' \
    '        if [ -n "$pid" ]; then' \
    '            kill -TERM "$pid" 2>/dev/null || true' \
    '        fi' \
    '    done' \
    '' \
    '    for pid in "$APP_PID" "$TUNNEL_PID"; do' \
    '        if [ -n "$pid" ]; then' \
    '            wait "$pid" 2>/dev/null || true' \
    '        fi' \
    '    done' \
    '}' \
    '' \
    'trap cleanup EXIT' \
    'trap "exit 0" INT TERM' \
    '' \
    'if [ -z "${TUNNEL_TOKEN:-}" ]; then' \
    '    echo "ERROR: TUNNEL_TOKEN is not set." >&2' \
    '    exit 1' \
    'fi' \
    '' \
    'echo "Starting AxonHub..."' \
    '/app/axonhub &' \
    'APP_PID=$!' \
    '' \
    'echo "Starting Cloudflare Tunnel using HTTP/2..."' \
    'cloudflared tunnel --no-autoupdate --protocol http2 run --token "$TUNNEL_TOKEN" &' \
    'TUNNEL_PID=$!' \
    '' \
    'while kill -0 "$APP_PID" 2>/dev/null && kill -0 "$TUNNEL_PID" 2>/dev/null; do' \
    '    sleep 2' \
    'done' \
    '' \
    'echo "ERROR: AxonHub or Cloudflare Tunnel has exited." >&2' \
    'exit 1' \
    > /usr/local/bin/start.sh && \
    chmod 755 /usr/local/bin/start.sh

USER 10014

EXPOSE 8090

ENTRYPOINT ["/sbin/tini", "--", "/usr/local/bin/start.sh"]
