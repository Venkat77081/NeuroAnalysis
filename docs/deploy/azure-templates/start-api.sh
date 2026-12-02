#!/bin/sh
# NeuroCapture PLATFORM: start (or restart) the API with its secrets read from Key Vault.
# Copy to /srv/nc/start-api.sh, set VAULT and IMG, run with sudo.
# Start after a reboot: sudo crontab -e  →  @reboot /srv/nc/start-api.sh
set -eu
VAULT=nc-kv-CHANGE-ME
IMG=neurocapture-api:1.0.0

az login --identity --allow-no-subscriptions >/dev/null
s() { az keyvault secret show --vault-name "$VAULT" -n "$1" --query value -o tsv; }      # required
o() { az keyvault secret show --vault-name "$VAULT" -n "$1" --query value -o tsv 2>/dev/null || true; }  # optional

mkdir -p /srv/nc/keys
s platform-signing-key > /srv/nc/keys/platform-signing.pem
s server-public-key    > /srv/nc/keys/server-public.pem
chmod 600 /srv/nc/keys/*.pem && chown 10001 /srv/nc/keys/*.pem   # the API container's user

set -- \
  -e "NC_DATABASE_URL=$(s db-url)" \
  -e "NC_JWT_SECRET=$(s jwt-secret)" \
  -e "NC_ACCOUNT_PEPPER=$(s account-pepper)" \
  -e "NC_SMTP_USERNAME=$(s smtp-username)" \
  -e "NC_SMTP_PASSWORD=$(s smtp-password)"
v=$(o azure-client-secret);   [ -z "$v" ] || set -- "$@" -e "NC_AZURE_CLIENT_SECRET=$v"
v=$(o aws-access-key-id);     [ -z "$v" ] || set -- "$@" -e "NC_S3_ACCESS_KEY=$v"
v=$(o aws-secret-access-key); [ -z "$v" ] || set -- "$@" -e "NC_S3_SECRET_KEY=$v"

docker rm -f nc-api 2>/dev/null || true
docker run -d --name nc-api --restart unless-stopped -p 127.0.0.1:8000:8000 \
  -v /srv/nc/keys:/keys:ro -v /srv/nc/src/config:/srv/config:ro \
  "$@" --env-file /srv/nc/api.env "$IMG"
echo "started; check: curl -s http://127.0.0.1:8000/health"
