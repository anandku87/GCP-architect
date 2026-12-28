# Reference the Shared VPC created in 02-network-shared-vpc
data "google_compute_network" "shared_vpc" {
  name    = var.shared_vpc_name
  project = var.net_host_project_id
}

# 1. BigQuery Dataset for Analytics & ML Features (₹0 idle / free tier)
resource "google_bigquery_dataset" "mlops" {
  project                    = var.data_project_id
  dataset_id                 = "kubegrid_mlops"
  friendly_name              = "KubeGrid MLOps & Analytics"
  description                = "Datasets for ML features, training logs, and model evaluation"
  location                   = var.region
  delete_contents_on_destroy = false

  labels = {
    env        = "prod"
    managed_by = "terraform"
    platform   = "kubegrid"
  }
}

# 2. GCS Bucket for Model Weights, Checkpoints & MLflow Artifacts (₹0 while empty)
resource "google_storage_bucket" "ml_models" {
  project                     = var.data_project_id
  name                        = var.model_bucket_name
  location                    = var.region
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false

  versioning {
    enabled = true
  }

  lifecycle_rule {
    condition {
      num_newer_versions = 3
    }
    action {
      type = "Delete"
    }
  }

  labels = {
    env        = "prod"
    managed_by = "terraform"
    platform   = "kubegrid"
  }
}

# 3. Private Cloud SQL PostgreSQL 16 (OFF by default to keep idle cost ₹0)
resource "google_sql_database_instance" "postgres" {
  count               = var.enable_cloud_sql ? 1 : 0
  project             = var.data_project_id
  name                = "sql-kubegrid-mlops"
  database_version    = "POSTGRES_16"
  region              = var.region
  deletion_protection = false # Set true before real production data

  settings {
    tier              = var.cloud_sql_tier
    availability_type = "ZONAL" # Switch to REGIONAL for prod HA
    disk_size         = 10
    disk_type         = "PD_SSD"
    disk_autoresize   = true

    ip_configuration {
      ipv4_enabled    = false # Strictly private IP via PSA (10.0.10.0/24)
      private_network = data.google_compute_network.shared_vpc.id
      ssl_mode        = "ENCRYPTED_ONLY"
    }

    database_flags {
      name  = "cloudsql.iam_authentication"
      value = "on"
    }

    backup_configuration {
      enabled = true
    }
  }
}

resource "google_sql_database" "mlflow" {
  count    = var.enable_cloud_sql ? 1 : 0
  project  = var.data_project_id
  name     = "mlflow"
  instance = google_sql_database_instance.postgres[0].name
}

