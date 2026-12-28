output "vpc_id" {
  value = google_compute_network.shared.id
}

output "vpc_self_link" {
  value = google_compute_network.shared.self_link
}

output "dev_gke_subnet" {
  value = {
    name           = google_compute_subnetwork.dev_gke.name
    self_link      = google_compute_subnetwork.dev_gke.self_link
    pods_range     = "dev-gke-pods"
    services_range = "dev-gke-services"
    master_cidr    = var.dev_master_cidr
  }
}

output "prod_gke_subnet" {
  value = {
    name           = google_compute_subnetwork.prod_gke.name
    self_link      = google_compute_subnetwork.prod_gke.self_link
    pods_range     = "prod-gke-pods"
    services_range = "prod-gke-services"
    master_cidr    = var.prod_master_cidr
  }
}

output "psa_range_name" {
  value = google_compute_global_address.psa_range.name
}

