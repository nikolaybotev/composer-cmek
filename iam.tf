# --- Environment CMEK IAM (under test) --------------------------------------
# Bound only on google_kms_crypto_key.composer (env key).
# Docs list Composer SA. Compute SA is optional via grant_compute_cmek_iam.

resource "google_kms_crypto_key_iam_member" "composer_sa_encrypter" {
  crypto_key_id = google_kms_crypto_key.composer.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = local.composer_service_agent

  depends_on = [google_project_service_identity.composer]
}

resource "google_kms_crypto_key_iam_member" "compute_sa_encrypter" {
  count = var.grant_compute_cmek_iam ? 1 : 0

  crypto_key_id = google_kms_crypto_key.composer.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = local.compute_service_agent
}

# --- Bucket CMEK IAM (separate key; not part of the Composer SA vs Compute test)

resource "google_kms_crypto_key_iam_member" "gcs_sa_bucket_encrypter" {
  crypto_key_id = google_kms_crypto_key.bucket.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = local.gcs_service_agent
}

# --- Environment service account --------------------------------------------

resource "google_service_account" "composer" {
  account_id   = "${var.environment_name}-sa"
  display_name = "Composer CMEK IAM test SA"
  project      = var.project_id

  depends_on = [google_project_service.required]
}

resource "google_project_iam_member" "composer_worker" {
  project = var.project_id
  role    = "roles/composer.worker"
  member  = "serviceAccount:${google_service_account.composer.email}"
}

# Custom bucket: Composer does not auto-grant missing bucket IAM.
resource "google_storage_bucket_iam_member" "composer_object_admin" {
  bucket = google_storage_bucket.composer.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.composer.email}"
}

resource "google_storage_bucket_iam_member" "composer_legacy_bucket_reader" {
  bucket = google_storage_bucket.composer.name
  role   = "roles/storage.legacyBucketReader"
  member = "serviceAccount:${google_service_account.composer.email}"
}
