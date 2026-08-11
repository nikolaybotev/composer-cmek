resource "google_kms_key_ring" "composer" {
  name     = "${var.environment_name}-keyring"
  location = var.region
  project  = var.project_id

  depends_on = [google_project_service.required]
}

# Environment CMEK — used only by google_composer_environment.encryption_config.
# This is the key whose IAM is under test (Composer SA vs Compute SA).
resource "google_kms_crypto_key" "composer" {
  name     = "${var.environment_name}-key"
  key_ring = google_kms_key_ring.composer.id
  purpose  = "ENCRYPT_DECRYPT"

  rotation_period = "2592000s" # 30 days

  labels = merge(var.labels, {
    scope = "composer-env"
  })

  lifecycle {
    prevent_destroy = false
  }
}

# Bucket CMEK — used only by the custom environment bucket.
# Separate from the env key so GCS IAM cannot muddy the Composer CMEK IAM test.
resource "google_kms_crypto_key" "bucket" {
  name     = "${var.environment_name}-bucket-key"
  key_ring = google_kms_key_ring.composer.id
  purpose  = "ENCRYPT_DECRYPT"

  rotation_period = "2592000s" # 30 days

  labels = merge(var.labels, {
    scope = "composer-bucket"
  })

  lifecycle {
    prevent_destroy = false
  }
}
