#!/bin/sh
# NeuroCapture HOSPITAL connector: start (or restart) it with its secrets read from Key Vault.
# Copy to /srv/ncc/start-connector.sh, set VAULT and IMG, run with sudo.
# Start after a reboot: sudo crontab -e  →  @reboot /srv/ncc/start-connector.sh
set -eu
VAULT=nc-hosp-kv-CHANGE-ME
IMG=neurocapture-connector:analysis-1.0.0     # or neurocapture-connector:1.0.0 without biomarkers

az login --identity --allow-no-subscriptions >/dev/null
s() { az keyvault secret show --vault-name "$VAULT" -n "$1" --query value -o tsv; }      # required
o() { az keyvault secret show --vault-name "$VAULT" -n "$1" --query value -o tsv 2>/dev/null || true; }  # optional

set -- -e "NCC_DATABASE_URL=$(s db-url)"
v=$(o smtp-password);   [ -z "$v" ] || set -- "$@" -e "NCC_SMTP_PASSWORD=$v"
v=$(o twilio-token);    [ -z "$v" ] || set -- "$@" -e "NCC_TWILIO_AUTH_TOKEN=$v"
v=$(o sms-http-token);  [ -z "$v" ] || set -- "$@" -e "NCC_SMS_HTTP_TOKEN=$v"
v=$(o fhir-token);      [ -z "$v" ] || set -- "$@" -e "NCC_FHIR_BEARER_TOKEN=$v"
v=$(o records-sql-url); [ -z "$v" ] || set -- "$@" -e "NCC_RECORDS_SQL_URL=$v"

docker rm -f nc-connector 2>/dev/null || true
docker run -d --name nc-connector --restart unless-stopped -p 127.0.0.1:8100:8100 \
  -v /srv/ncc/data:/data \
  "$@" --env-file /srv/ncc/connector.env "$IMG"
echo "started; check: curl -s http://127.0.0.1:8100/health"
