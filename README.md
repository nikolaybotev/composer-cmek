# composer-cmek

Minimal **Composer 3** (Managed Airflow Gen 3) Terraform stack with CMEK and a
custom CMEK-encrypted environment bucket.

Built to answer one question: for a Composer 3 environment CMEK, do you need
`roles/cloudkms.cryptoKeyEncrypterDecrypter` on the **Compute Engine service
agent**, or only on the **Composer service agent** (as the docs say)?

## Result (verified)

**Docs are correct for Composer 3.** Only the Composer service agent needs
CryptoKey Encrypter/Decrypter on the **environment** CMEK.

| Principal on env CMEK | Role | Required? |
| --- | --- | --- |
| `service-PROJECT_NUMBER@cloudcomposer-accounts.iam.gserviceaccount.com` | Cloud KMS CryptoKey Encrypter/Decrypter | **Yes** |
| `service-PROJECT_NUMBER@compute-system.iam.gserviceaccount.com` | Cloud KMS CryptoKey Encrypter/Decrypter | **No** (not required) |

Verified on project `feelinsosweet` (`us-east4`), 2026-08-11:

1. Created Composer 3 env with `encryption_config` and a custom bucket.
2. Env CMEK IAM: **Composer SA only** (`grant_compute_cmek_iam = false`).
3. Environment reached `RUNNING`.
4. Deployed and successfully ran `cmek_hello_world` (XCom + Airflow Variable +
   task logs — all env-CMEK data paths).

Console Permissions on `composer-cmek-test-key` showed the Composer service
agent with Encrypter/Decrypter and **no** Compute Engine service agent binding.

You can drop Compute SA CMEK encrypt/decrypt grants that were carried over from
Composer 2 / GKE-era setups when moving to Composer 3.

Official reference:
[Configure CMEK encryption (Composer 3)](https://cloud.google.com/composer/docs/composer-3/configure-cmek-encryption)

## Key design: two separate CMEK keys

Do **not** share one key between the environment and the custom bucket. A shared
key makes GCS bucket IAM look like “extra” env CMEK principals and muddies the
Composer-vs-Compute test.

| Key | Used by | Who gets Encrypter/Decrypter |
| --- | --- | --- |
| `*-key` (env) | `google_composer_environment` → `encryption_config.kms_key_name` | Composer SA (always); Compute SA only if `grant_compute_cmek_iam=true` |
| `*-bucket-key` | Custom bucket `encryption.default_kms_key_name` | GCS SA only |

What each key protects (high level):

- **Env CMEK:** Airflow DB (metadata, XCom, Variables/Connections), task logs,
  secrets, task-queue disks, component images, etc. (see Google’s CMEK page).
- **Bucket CMEK:** Objects in the custom environment bucket (DAG files, etc.).

## Layout

```
apis.tf          Enable APIs + Composer service identity
kms.tf           Keyring + env key + bucket key
iam.tf           CMEK IAM (env vs bucket) + Composer worker SA
bucket.tf        Custom regional Standard bucket (bucket CMEK)
composer.tf      Composer 3 small env (env CMEK + storage_config)
dags.tf          Upload sample DAG to the custom bucket
dags/            cmek_hello_world.py
```

## Quick start

```bash
gcloud auth application-default login
gcloud config set project YOUR_PROJECT_ID

cp terraform.tfvars.example terraform.tfvars
# set project_id (and region if needed)
# leave grant_compute_cmek_iam = false for the docs path

terraform init
terraform apply
```

Composer create is typically 25–40+ minutes. CMEK on an environment is
**create-time only** — you cannot add it later.

### Toggle Compute SA (A/B)

```hcl
grant_compute_cmek_iam = false  # docs path (default) — verified working
# grant_compute_cmek_iam = true  # only if you need to compare
```

Changing this after the env exists does not re-test create-time KMS checks;
destroy and recreate the environment if you need a clean A/B.

## Sample DAG

`dags/cmek_hello_world.py` writes:

- XCom (Airflow DB → env CMEK)
- Airflow Variable `cmek_hello_world_last_run` (env CMEK)
- Task logs (Logging → env CMEK)

The DAG file object in GCS uses the **bucket** CMEK.

Trigger after the env is `RUNNING` and the DAG has synced:

```bash
gcloud composer environments run ENVIRONMENT_NAME \
  --location REGION \
  dags trigger -- cmek_hello_world
```

## Cleanup

```bash
terraform destroy
```

Destroy is also slow. The bucket sets `force_destroy = true` so objects do not
block teardown. KMS keys enter a scheduled destroy window after delete.

## License

MIT — see [LICENSE](LICENSE).
