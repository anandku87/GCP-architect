# Lookup project numbers for Shared VPC GKE Service Agent IAM bindings
data "google_project" "dev" {
  project_id = var.dev_project_id
}

data "google_project" "prod" {
  project_id = var.prod_project_id
}

# 1. Custom Shared VPC
resource "google_compute_network" "shared" {
  name                    = var.vpc_name
  project                 = var.host_project_id
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"
}

# Enable Shared VPC Host + attach Service Projects
resource "google_compute_shared_vpc_host_project" "host" {
  project    = var.host_project_id
  depends_on = [google_compute_network.shared]
}

resource "google_compute_shared_vpc_service_project" "services" {
  for_each = toset([
    var.dev_project_id,
    var.prod_project_id,
    var.data_project_id,
  ])

  host_project    = google_compute_shared_vpc_host_project.host.project
  service_project = each.value
}

# 2. Subnets (Shared Mgmt, Proxy-only, Dev GKE, Prod GKE)
resource "google_compute_subnetwork" "shared_mgmt" {
  name                     = "snet-shared-mgmt"
  project                  = var.host_project_id
  region                   = var.region
  network                  = google_compute_network.shared.id
  ip_cidr_range            = "10.0.0.0/24"
  private_ip_google_access = true
}

resource "google_compute_subnetwork" "shared_proxy" {
  name          = "snet-shared-proxy"
  project       = var.host_project_id
  region        = var.region
  network       = google_compute_network.shared.id
  ip_cidr_range = "10.0.2.0/23"
  purpose       = "REGIONAL_MANAGED_PROXY"
  role          = "ACTIVE"
}

resource "google_compute_subnetwork" "dev_gke" {
  name                     = "snet-dev-gke-nodes"
  project                  = var.host_project_id
  region                   = var.region
  network                  = google_compute_network.shared.id
  ip_cidr_range            = "10.10.0.0/24"
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "dev-gke-services"
    ip_cidr_range = "10.10.16.0/22"
  }

  secondary_ip_range {
    range_name    = "dev-gke-pods"
    ip_cidr_range = "10.10.64.0/19"
  }
}

resource "google_compute_subnetwork" "prod_gke" {
  name                     = "snet-prod-gke-nodes"
  project                  = var.host_project_id
  region                   = var.region
  network                  = google_compute_network.shared.id
  ip_cidr_range            = "10.20.0.0/22"
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "prod-gke-services"
    ip_cidr_range = "10.20.16.0/20"
  }

  secondary_ip_range {
    range_name    = "prod-gke-pods"
    ip_cidr_range = "10.20.128.0/17"
  }

  log_config {
    aggregation_interval = "INTERVAL_30_SEC"
    flow_sampling        = 0.5
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

# 3. Private Service Access (for private Cloud SQL in prj-kubegrid-data-prod)
resource "google_compute_global_address" "psa_range" {
  name          = "psa-managed-services"
  project       = var.host_project_id
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  address       = "10.0.10.0"
  prefix_length = 24
  network       = google_compute_network.shared.id
}

resource "google_service_networking_connection" "psa" {
  network                 = google_compute_network.shared.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.psa_range.name]
}

# 4. Cloud Router + Cloud NAT (controlled outbound egress for private nodes)
resource "google_compute_router" "nat_router" {
  name    = "rtr-kubegrid-nat"
  project = var.host_project_id
  region  = var.region
  network = google_compute_network.shared.id
}

resource "google_compute_router_nat" "nat" {
  name                               = "nat-kubegrid-shared"
  project                            = var.host_project_id
  region                             = var.region
  router                             = google_compute_router.nat_router.name
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# 5. Firewall Rules (Default-Deny + IAP + Health Checks + GKE Master Webhooks)
resource "google_compute_firewall" "allow_iap_ssh" {
  name          = "fw-allow-iap-ssh"
  project       = var.host_project_id
  network       = google_compute_network.shared.name
  direction     = "INGRESS"
  priority      = 1000
  source_ranges = ["35.235.240.0/20"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

resource "google_compute_firewall" "allow_health_checks" {
  name          = "fw-allow-gcp-health-checks"
  project       = var.host_project_id
  network       = google_compute_network.shared.name
  direction     = "INGRESS"
  priority      = 1000
  source_ranges = ["35.191.0.0/16", "130.211.0.0/22"]

  allow {
    protocol = "tcp"
  }
}

resource "google_compute_firewall" "allow_dev_master_webhooks" {
  name               = "fw-allow-dev-gke-webhooks"
  project            = var.host_project_id
  network            = google_compute_network.shared.name
  direction          = "INGRESS"
  priority           = 1000
  source_ranges      = [var.dev_master_cidr]
  destination_ranges = ["10.10.0.0/24"]

  allow {
    protocol = "tcp"
    ports    = ["8443", "9443", "10260"]
  }
}

resource "google_compute_firewall" "allow_prod_master_webhooks" {
  name               = "fw-allow-prod-gke-webhooks"
  project            = var.host_project_id
  network            = google_compute_network.shared.name
  direction          = "INGRESS"
  priority           = 1000
  source_ranges      = [var.prod_master_cidr]
  destination_ranges = ["10.20.0.0/22"]

  allow {
    protocol = "tcp"
    ports    = ["8443", "9443", "10260"]
  }
}

# 6. Shared VPC Subnet IAM (prevents GKE creation failures on Service Projects)
locals {
  dev_subnet_members = toset([
    "serviceAccount:${data.google_project.dev.number}@cloudservices.gserviceaccount.com",
    "serviceAccount:service-${data.google_project.dev.number}@container-engine-robot.iam.gserviceaccount.com",
  ])

  prod_subnet_members = toset([
    "serviceAccount:${data.google_project.prod.number}@cloudservices.gserviceaccount.com",
    "serviceAccount:service-${data.google_project.prod.number}@container-engine-robot.iam.gserviceaccount.com",
  ])
}

resource "google_compute_subnetwork_iam_member" "dev_network_user" {
  for_each   = local.dev_subnet_members
  project    = var.host_project_id
  region     = var.region
  subnetwork = google_compute_subnetwork.dev_gke.name
  role       = "roles/compute.networkUser"
  member     = each.value
}

resource "google_compute_subnetwork_iam_member" "prod_network_user" {
  for_each   = local.prod_subnet_members
  project    = var.host_project_id
  region     = var.region
  subnetwork = google_compute_subnetwork.prod_gke.name
  role       = "roles/compute.networkUser"
  member     = each.value
}

# Allow GKE Service Agents to manage firewall rules / LBs inside the Host Project
resource "google_project_iam_member" "gke_host_service_agent_user" {
  for_each = toset([
    "serviceAccount:service-${data.google_project.dev.number}@container-engine-robot.iam.gserviceaccount.com",
    "serviceAccount:service-${data.google_project.prod.number}@container-engine-robot.iam.gserviceaccount.com",
  ])

  project = var.host_project_id
  role    = "roles/container.hostServiceAgentUser"
  member  = each.value
}

