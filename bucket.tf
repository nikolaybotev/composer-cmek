resource "random_id" "bucket_suffix" {
  byte_length = 4
}

resource "google_storage_bucket" "composer" {
  name                        = "${var.environment_name}-${var.region}-${random_id.bucket_suffix.hex}"
  location                    = var.region
  project                     = var.project_id
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  force_destroy               = true
  # Do not enable hierarchical namespace — Composer custom buckets forbid it.

  versioning {
    enabled = true
  }

  encryption {
    default_kms_key_name = google_kms_crypto_key.bucket.id
  }

  labels = var.labels

  depends_on = [
    google_kms_crypto_key_iam_member.gcs_sa_bucket_encrypter,
    google_project_service.required,
  ]
}
