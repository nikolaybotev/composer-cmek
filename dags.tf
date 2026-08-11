resource "google_storage_bucket_object" "cmek_hello_world_dag" {
  name   = "dags/cmek_hello_world.py"
  bucket = google_storage_bucket.composer.name
  source = "${path.module}/dags/cmek_hello_world.py"

  content_type = "text/x-python"

  depends_on = [google_composer_environment.test]
}
