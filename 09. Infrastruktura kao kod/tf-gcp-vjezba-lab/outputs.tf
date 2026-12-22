output "bucket_url" {
  value = google_storage_bucket.files.url
}

output "hello_url" {
  description = "Readable only with a token (no public access): gcloud storage cat <this>"
  value       = "gs://${google_storage_bucket.files.name}/${google_storage_bucket_object.hello.name}"
}

output "secrets" {
  description = "Names only, never the values"
  value       = keys(google_secret_manager_secret.app)
}
