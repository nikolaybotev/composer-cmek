output "environment_name" {
  description = "Composer environment name"
  value       = google_composer_environment.test.name
}

output "airflow_uri" {
  description = "Airflow UI URL"
  value       = google_composer_environment.test.config[0].airflow_uri
}

output "composer_kms_key_id" {
  description = "CMEK key used by the Composer environment (IAM under test)"
  value       = google_kms_crypto_key.composer.id
}

output "bucket_kms_key_id" {
  description = "Separate CMEK key used only by the custom environment bucket"
  value       = google_kms_crypto_key.bucket.id
}

output "custom_bucket" {
  description = "Custom environment bucket"
  value       = google_storage_bucket.composer.name
}

output "composer_service_agent" {
  description = "Composer service agent granted encrypt/decrypt on the env CMEK"
  value       = local.composer_service_agent
}

output "gcs_service_agent" {
  description = "GCS service agent granted encrypt/decrypt on the bucket CMEK only"
  value       = local.gcs_service_agent
}

output "compute_service_agent" {
  description = "Compute service agent (granted on env CMEK only when grant_compute_cmek_iam=true)"
  value       = local.compute_service_agent
}

output "grant_compute_cmek_iam" {
  description = "Whether Compute SA has CMEK IAM on the env key in this apply"
  value       = var.grant_compute_cmek_iam
}

output "encryption_config" {
  description = "Resolved Composer encryption config"
  value       = try(google_composer_environment.test.config[0].encryption_config, null)
}
