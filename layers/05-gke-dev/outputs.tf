output "cluster_name" {
  value = google_container_cluster.dev.name
}

output "cluster_endpoint" {
  value = google_container_cluster.dev.endpoint
}

output "cluster_ca_certificate" {
  value     = google_container_cluster.dev.master_auth[0].cluster_ca_certificate
  sensitive = true
}

output "get_credentials_cmd" {
  value = "gcloud container clusters get-credentials ${google_container_cluster.dev.name} --zone ${var.zone} --project ${var.dev_project_id}"
}

