data "google_project" "current" {
  project_id = var.project_id

  depends_on = [google_project_service.required]
}

data "google_storage_project_service_account" "gcs" {
  project = var.project_id

  depends_on = [google_project_service.required]
}

locals {
  project_number = data.google_project.current.number

  # Docs: https://cloud.google.com/composer/docs/composer-3/configure-cmek-encryption
  composer_service_agent = "serviceAccount:service-${local.project_number}@cloudcomposer-accounts.iam.gserviceaccount.com"

  # Not listed in Composer 3 CMEK docs; included only when grant_compute_cmek_iam=true
  compute_service_agent = "serviceAccount:service-${local.project_number}@compute-system.iam.gserviceaccount.com"

  gcs_service_agent = "serviceAccount:${data.google_storage_project_service_account.gcs.email_address}"
}
