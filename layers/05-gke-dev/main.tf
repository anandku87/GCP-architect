# Reference existing Shared VPC & Dev subnet from 02-network-shared-vpc
data "google_compute_network" "shared_vpc" {
  name    = "vpc-kubegrid-shared"
  project = var.net_host_project_id
}

data "google_compute_subnetwork" "dev_gke" {
  name    = "snet-dev-gke-nodes"
  project = var.net_host_project_id
  region  = var.region
}

# 1. Dedicated least-privilege Node Service Account
resource "google_service_account" "gke_nodes" {
  project      = var.dev_project_id
  account_id   = "sa-gke-dev-nodes"
  display_name = "GKE Dev Node Pool Service Account"
}

resource "google_project_iam_member" "node_roles" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/monitoring.viewer",
    "roles/stackdriver.resourceMetadata.writer",
  ])

  project = var.dev_project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

# Allow dev nodes to pull container images privately from infra-platform-518415
resource "google_project_iam_member" "node_ar_reader" {
  project = var.infra_project_id
  role    = "roles/artifactregistry.reader"
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

# 2. Private Zonal GKE Cluster (Dataplane V2 + Workload Identity + Groups RBAC)
resource "google_container_cluster" "dev" {
  name                     = var.cluster_name
  project                  = var.dev_project_id
  location                 = var.zone
  remove_default_node_pool = true
  initial_node_count       = 1
  deletion_protection      = false # Set true for production clusters

  network    = data.google_compute_network.shared_vpc.id
  subnetwork = data.google_compute_subnetwork.dev_gke.id

  datapath_provider = "ADVANCED_DATAPATH" # Built-in Cilium eBPF Dataplane V2

  ip_allocation_policy {
    cluster_secondary_range_name  = "dev-gke-pods"
    services_secondary_range_name = "dev-gke-services"
  }

  private_cluster_config {
    enable_private_nodes    = true # Worker nodes have no public IPs
    enable_private_endpoint = false
    master_ipv4_cidr_block  = "172.16.0.0/28"
  }

  master_authorized_networks_config {
    cidr_blocks {
      cidr_block   = var.master_authorized_cidr
      display_name = "dev-admin-access"
    }
  }

  workload_identity_config {
    workload_pool = "${var.dev_project_id}.svc.id.goog"
  }

  authenticator_groups_config {
    security_group = var.gke_security_group
  }

  release_channel {
    channel = "REGULAR"
  }

  # Avoid double-billing: let EFK & kube-prometheus-stack own workload telemetry
  logging_config {
    enable_components = ["SYSTEM_COMPONENTS"]
  }

  monitoring_config {
    enable_components = ["SYSTEM_COMPONENTS"]
    managed_prometheus {
      enabled = false
    }
  }

  enable_shielded_nodes = true

  resource_labels = {
    env        = "dev"
    platform   = "kubegrid"
    managed_by = "terraform"
  }

  depends_on = [
    google_project_iam_member.node_roles,
    google_project_iam_member.node_ar_reader,
  ]
}

# 3. Spot CPU Node Pool (cost-optimized, scales down to 0)
resource "google_container_node_pool" "spot_cpu" {
  name               = "np-dev-spot-cpu"
  project            = var.dev_project_id
  location           = var.zone
  cluster            = google_container_cluster.dev.name
  initial_node_count = var.node_count
  max_pods_per_node  = 64 # Reserves /25 per node instead of /24

  autoscaling {
    min_node_count = 0
    max_node_count = var.max_nodes
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  node_config {
    spot            = true
    machine_type    = var.machine_type
    disk_size_gb    = 50
    disk_type       = "pd-balanced"
    service_account = google_service_account.gke_nodes.email

    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform",
    ]

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }

    labels = {
      env      = "dev"
      pool     = "spot-cpu"
      platform = "kubegrid"
    }
  }

  lifecycle {
    ignore_changes = [initial_node_count]
  }
}

