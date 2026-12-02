#!/bin/sh
# Loads a filled secrets file into an Azure Key Vault.
#   ./load-secrets.sh <vault-name> <secrets-file>
# Each line is  name=value  or  name=@path/to/file  (multi-line files such as PEM keys).
# Lines that start with # and lines with an empty value are skipped.
# Delete the filled secrets file afterwards: the vault is the only copy that should stay online.
set -eu
[ $# -eq 2 ] || { echo "usage: $0 <vault-name> <secrets-file>" >&2; exit 2; }
vault=$1
file=$2
while IFS= read -r line || [ -n "$line" ]; do
  case "$line" in ''|'#'*) continue ;; esac
  name=${line%%=*}
  value=${line#*=}
  [ -n "$value" ] || { echo "skip  $name (empty)"; continue; }
  case "$value" in
    @*) az keyvault secret set --vault-name "$vault" -n "$name" --file "${value#@}" -o none ;;
    *) az keyvault secret set --vault-name "$vault" -n "$name" --value "$value" -o none ;;
  esac
  echo "set   $name"
done < "$file"
