resource "google_project_service" "required" {
  for_each = toset([
    "composer.googleapis.com",
    "compute.googleapis.com",
    "cloudkms.googleapis.com",
    "storage.googleapis.com",
    "iam.googleapis.com",
    "serviceusage.googleapis.com",
  ])

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# Ensures the Composer service agent exists before we bind CMEK IAM.
resource "google_project_service_identity" "composer" {
  provider = google-beta

  project = var.project_id
  service = "composer.googleapis.com"

  depends_on = [google_project_service.required]
}
