# Azure templates: Key Vault, secrets and settings

Ready-to-fill files for the Azure guides:

- the platform: [`../azure-platform.md`](../azure-platform.md) and [`../azure-platform-portal.md`](../azure-platform-portal.md);
- the hospital: [`../azure-hospital.md`](../azure-hospital.md) and [`../azure-hospital-portal.md`](../azure-hospital-portal.md).

**Where passwords go.** Never put them in code or in Git. Secrets go into **Key Vault**. Settings that
are not secret go into an **`.env` file on the VM**. The start script reads the secrets from Key
Vault each time it starts the container, and passes them in.

| File                             | For      | What it is                                                                              |
| -------------------------------- | -------- | --------------------------------------------------------------------------------------- |
| `keyvault.json`                  | both     | ARM template that creates the Key Vault and gives the VM, and you, access to it         |
| `load-secrets.sh`                | both     | Loads a filled secrets file into the vault                                              |
| `platform-secrets.template`      | platform | Every platform secret, with how to create it                                            |
| `platform-api.env.example`       | platform | The API's non-secret settings: copy to `/srv/nc/api.env`                                |
| `start-api.sh`                   | platform | Starts the API with secrets from Key Vault: copy to `/srv/nc/start-api.sh`              |
| `hospital-secrets.template`      | hospital | Every connector secret                                                                  |
| `hospital-connector.env.example` | hospital | The connector's non-secret settings: copy to `/srv/ncc/connector.env`                   |
| `start-connector.sh`             | hospital | Starts the connector with secrets from Key Vault: copy to `/srv/ncc/start-connector.sh` |

## Step 1: Create the vault from the template (after the VM exists)

You need the VM's identity ID: VM → **Identity** → System assigned → **Object (principal) ID**.

**In the portal:**

1. Search **Deploy a custom template** → **Build your own template in the editor** → **Load file**.
2. Choose `keyvault.json` → **Save**.
3. Fill in:
   - resource group `nc-prod` (platform) or `nc-hosp` (hospital);
   - **Vault Name** (`nc-kv-<unique>` or `nc-hosp-kv-<unique>`);
   - **Vm Principal Id**;
   - **Admin Principal Id**: your own object ID, from Entra ID → Users → you → Object ID.
4. **Review + create** → **Create**.

**With the CLI:**

```bash
az deployment group create -g nc-prod --template-file keyvault.json \
  --parameters vaultName=nc-kv-<unique> \
  vmPrincipalId=$(az vm show -g nc-prod -n nc-api --query identity.principalId -o tsv) \
  adminPrincipalId=$(az ad signed-in-user show --query id -o tsv)
```

The vault uses Azure RBAC, with soft delete and **purge protection**: a deleted vault can be
recovered for 90 days. The VM gets **Key Vault Secrets User** (read only), and you get **Key Vault
Secrets Officer**.

## Step 2: Fill and load the secrets

Do this on your own computer, or in Cloud Shell (upload the files there).

1. Copy the template and fill in each value. The platform's key files are made with the
   `openssl` commands written in the template.

   ```bash
   cp platform-secrets.template platform-secrets.txt
   ```

2. Load it into the vault:

   ```bash
   ./load-secrets.sh nc-kv-<unique> platform-secrets.txt
   ```

   - Lines like `name=@file.pem` load a whole file, such as a key.
   - Empty values are skipped: leave the AWS lines empty if no hospital uses S3.

3. **Delete** the filled file and the `.pem` files. Keep only the offline copies the template asks
   for: `server-private.pem` and `account-pepper`.

For a hospital, do the same with `hospital-secrets.template` and the hospital's vault. Fill only
what applies: Twilio **or** your SMS gateway; FHIR token **or** SQL URL.

**Portal alternative:** vault → **Secrets** → **+ Generate/Import**. Use exactly the names in the
template. Multi-line key files need Cloud Shell (`az keyvault secret set --file`).

## Step 3: Settings and start script on the VM

**Platform:**

1. Copy and edit the settings:

   ```bash
   cp platform-api.env.example /srv/nc/api.env
   ```

   Edit the addresses and `NC_AZURE_CLIENT_ID`.

2. Install the start script:

   ```bash
   sudo cp start-api.sh /srv/nc/start-api.sh
   ```

   Set `VAULT` and `IMG` at the top of the script.

3. Start the API:

   ```bash
   sudo /srv/nc/start-api.sh
   ```

**Hospital:**

1. Copy and edit the settings:

   ```bash
   cp hospital-connector.env.example /srv/ncc/connector.env
   ```

   Edit the site ID, platform fingerprint, FHIR, e-mail and SMS settings.

2. Install the start script:

   ```bash
   sudo cp start-connector.sh /srv/ncc/start-connector.sh
   ```

   Set `VAULT` and `IMG` at the top of the script.

3. Start the connector:

   ```bash
   sudo /srv/ncc/start-connector.sh
   ```

The secret **names** must match the templates exactly: the start scripts read the secrets by name.
Optional secrets that are not in the vault (AWS, SMS gateway, FHIR token, SQL URL) are simply not
passed.

## Changing a secret later

1. Set the new value in the vault (portal → Secrets → the secret → **+ New Version**, or
   `az keyvault secret set`).
2. Run the start script again. It reads the new value.

Never change `account-pepper` after go-live.
