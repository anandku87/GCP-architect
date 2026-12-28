output "bigquery_dataset_id" {
  value = google_bigquery_dataset.mlops.dataset_id
}

output "model_bucket_url" {
  value = google_storage_bucket.ml_models.url
}

output "cloud_sql_private_ip" {
  value = var.enable_cloud_sql ? google_sql_database_instance.postgres[0].private_ip_address : "disabled (enable_cloud_sql=false)"
}

output "cloud_sql_connection_name" {
  value = var.enable_cloud_sql ? google_sql_database_instance.postgres[0].connection_name : "disabled (enable_cloud_sql=false)"
}

