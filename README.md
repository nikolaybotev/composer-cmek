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

## Same-project vs other-project CMEK (does this test still apply?)

This stack put the keys in the **same project** as Composer. Two objections show up:

1. *“Your key is in the same project — isn’t it automatically usable by Composer / other service agents?”*
2. *“My key is in a dedicated KMS project — your test doesn’t apply to me.”*

**Neither changes the result.** Product service agents do **not** get encrypt/decrypt on a CMEK just because the key lives in their project. The grant that matters is still `roles/cloudkms.cryptoKeyEncrypterDecrypter` on the key (or key ring / KMS project) to the **product** service agent. A dedicated KMS project is a [governance / separation-of-duties best practice](https://docs.cloud.google.com/kms/docs/cmek-best-practices), not a different IAM protocol. Google also documents [same-project key storage](https://docs.cloud.google.com/kms/docs/separation-of-duties) as a valid model.

### Is same-project CMEK accessible by default?

**No.** Enabling an API auto-grants that product’s `*.serviceAgent` role on the **project**. Those roles are not Encrypter/Decrypter.

CMEK is envelope encryption performed by the product service agent. From
[Customer-managed encryption keys](https://docs.cloud.google.com/kms/docs/cmek): you must give the service agent access to the CMEK; revoke it and the service cannot use the key.

Compute’s own docs still require an explicit Encrypter/Decrypter grant, and they already distinguish the two projects (`KMS_PROJECT_ID` vs the Compute project’s `PROJECT_NUMBER`):
[Protect resources with Cloud KMS keys](https://cloud.google.com/compute/docs/disks/customer-managed-encryption). Same-project disks fail with `cloudkms.cryptoKeyVersions.useToEncrypt denied` until that grant exists.

### Evidence: which service-agent roles can actually use a key?

Do not audit hundreds of `*.serviceAgent` roles one by one. Use Google’s reverse index of **every** predefined role (including every service-agent role) that contains the crypto-use permissions:

[Cloud KMS roles and permissions](https://docs.cloud.google.com/iam/docs/roles-permissions/cloudkms)

| Permission | Service-agent roles that include it |
| --- | --- |
| `cloudkms.cryptoKeyVersions.useToEncrypt` | **only** `roles/cloudkmskacls.serviceAgent` |
| `cloudkms.cryptoKeyVersions.useToDecrypt` | `roles/cloudkmskacls.serviceAgent` and `roles/dlp.serviceAgent` |

Everyone else on that page (Owner, Encrypter/Decrypter, Encrypter, Crypto Operator, etc.) is **not** a product service-agent role.

So:

| Agent (typical auto role on the project) | Default encrypt/decrypt on same-project keys? |
| --- | --- |
| Composer `service-N@cloudcomposer-accounts…` | **No** — needs Encrypter/Decrypter on the key |
| Compute `service-N@compute-system…` (`roles/compute.serviceAgent`) | **No** |
| GCS `service-N@gs-project-accounts…` | **No** — bucket CMEK still needs Encrypter/Decrypter on the **bucket** key |
| Cloud KMS `service-N@gcp-sa-cloudkms…` (`roles/cloudkms.serviceAgent`) | **No** — create / get+set IAM only, not `useToEncrypt` / `useToDecrypt` |
| DLP (`roles/dlp.serviceAgent`) | **Decrypt only**, if DLP is enabled (project-level inheritance) |
| KACLS (`roles/cloudkmskacls.serviceAgent`) | Encrypt + decrypt (EKM / external wrapping) |

Console showing the Cloud KMS service agent on the key is expected and is **not** a hidden encrypt path.

**Autokey** is the other exception: it auto-grants Encrypter/Decrypter to the service agents that need the key. This repo uses **manual** keys, which do not.

### When same-project *would* confound a “who needs Encrypter/Decrypter” test

IAM inherits down the resource tree. A binding on the **project that contains the key** applies to every key in that project.

`cloudkms.cryptoKeyVersions.useToEncrypt` / `useToDecrypt` **are** in `roles/owner` and Encrypter/Decrypter. They are **not** in `roles/editor` (Editor can create keys, not use them) and not in `roles/compute.serviceAgent` / `roles/cloudkms.serviceAgent`.

The same-project test is invalid only if some **other** binding already gave the candidate agent crypto use via project / folder / org IAM, key-ring IAM, or Autokey. A dedicated KMS project makes that leak harder (workload-project Owner does not land on the key). It does not change **which** service agent must call KMS.

If your keys are in another project: you still grant Encrypter/Decrypter on those keys to `service-WORKLOAD_PROJECT_NUMBER@cloudcomposer-accounts.iam.gserviceaccount.com`. You still do **not** need the Compute agent on a Composer 3 **environment** CMEK.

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
