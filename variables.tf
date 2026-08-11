variable "project_id" {
  description = "GCP project ID for the Composer environment and CMEK key"
  type        = string
}

variable "region" {
  description = "Region for Composer, KMS key, and custom bucket (must match)"
  type        = string
  default     = "us-east4"
}

variable "environment_name" {
  description = "Composer environment name"
  type        = string
  default     = "composer-cmek-test"
}

variable "composer_image_version" {
  description = "Composer 3 image version"
  type        = string
  # https://cloud.google.com/composer/docs/composer-versions
  default = "composer-3-airflow-2.10.5"
}

variable "grant_compute_cmek_iam" {
  description = <<-EOT
    If true, also grant roles/cloudkms.cryptoKeyEncrypterDecrypter on the
    environment CMEK to the Compute Engine service agent
    (service-PROJECT_NUMBER@compute-system.iam.gserviceaccount.com).

    Google Composer 3 CMEK docs only list the Composer service agent (plus
    GCS for default buckets). Set false to validate the docs claim before
    dropping Compute CMEK IAM elsewhere.
  EOT
  type        = bool
  default     = false
}

variable "labels" {
  description = "Labels applied to created resources"
  type        = map(string)
  default = {
    purpose = "cmek-iam-test"
  }
}
