output "docker_repo_url" {
  value = "${var.region}-docker.pkg.dev/${var.infra_project_id}/${google_artifact_registry_repository.docker.repository_id}"
}

output "python_repo_url" {
  value = "${var.region}-python.pkg.dev/${var.infra_project_id}/${google_artifact_registry_repository.python.repository_id}"
}

output "dns_name_servers" {
  description = "Copy these 4 nameservers into GoDaddy when ready to delegate kubegrid.in DNS to GCP"
  value       = google_dns_managed_zone.public.name_servers
}

output "github_wif_provider" {
  value = google_iam_workload_identity_pool_provider.github.name
}

output "github_ci_service_account" {
  value = google_service_account.github_ci.email
}

