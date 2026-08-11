resource "google_composer_environment" "test" {
  name    = var.environment_name
  region  = var.region
  project = var.project_id
  labels  = var.labels

  storage_config {
    bucket = google_storage_bucket.composer.name
  }

  config {
    software_config {
      image_version = var.composer_image_version
    }

    node_config {
      service_account = google_service_account.composer.email
    }

    encryption_config {
      kms_key_name = google_kms_crypto_key.composer.id
    }

    # Keep the env tiny; this is only an IAM create-path test.
    workloads_config {
      scheduler {
        cpu        = 0.5
        memory_gb  = 2.0
        storage_gb = 1
        count      = 1
      }

      web_server {
        cpu        = 0.5
        memory_gb  = 2.0
        storage_gb = 1
      }

      worker {
        cpu        = 0.5
        memory_gb  = 2.0
        storage_gb = 1
        min_count  = 1
        max_count  = 1
      }
    }

    environment_size = "ENVIRONMENT_SIZE_SMALL"
  }

  depends_on = [
    google_project_iam_member.composer_worker,
    google_storage_bucket_iam_member.composer_object_admin,
    google_storage_bucket_iam_member.composer_legacy_bucket_reader,
    google_kms_crypto_key_iam_member.composer_sa_encrypter,
    google_kms_crypto_key_iam_member.compute_sa_encrypter,
  ]
}
