# 1. Enable required APIs on infra-platform-518415
resource "google_project_service" "infra_apis" {
  for_each = toset([
    "artifactregistry.googleapis.com",
    "iamcredentials.googleapis.com",
    "secretmanager.googleapis.com",
    "sts.googleapis.com",
  ])

  project            = var.infra_project_id
  service            = each.value
  disable_on_destroy = false
}

# 2. Artifact Registry Repositories (Docker/Helm OCI + Python for AI/MLOps)
resource "google_artifact_registry_repository" "docker" {
  project       = var.infra_project_id
  location      = var.region
  repository_id = "kubegrid-docker"
  description   = "Container images and Helm OCI charts for KubeGrid"
  format        = "DOCKER"

  depends_on = [google_project_service.infra_apis]
}

resource "google_artifact_registry_repository" "python" {
  project       = var.infra_project_id
  location      = var.region
  repository_id = "kubegrid-python"
  description   = "Private Python packages for AI/MLOps pipelines"
  format        = "PYTHON"

  depends_on = [google_project_service.infra_apis]
}

# 3. Cloud DNS Public Zone for kubegrid.in (in Shared VPC Host Project)
resource "google_dns_managed_zone" "public" {
  project     = var.net_host_project_id
  name        = "kubegrid-in-public"
  dns_name    = var.domain_name
  description = "Public DNS zone for kubegrid.in platform and GKE ingress"
  visibility  = "public"
}

# 4. GitHub Actions Workload Identity Federation (Keyless CI/CD)
resource "google_iam_workload_identity_pool" "github" {
  project                   = var.infra_project_id
  workload_identity_pool_id = "github-actions-pool"
  display_name              = "GitHub Actions Pool"
  description               = "OIDC pool for keyless CI/CD from GitHub Actions"

  depends_on = [google_project_service.infra_apis]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = var.infra_project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-oidc"
  display_name                       = "GitHub OIDC Provider"

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.actor"      = "assertion.actor"
    "attribute.repository" = "assertion.repository"
  }

  attribute_condition = "assertion.repository == '${var.github_repo}'"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

# Service Account impersonated by GitHub Actions
resource "google_service_account" "github_ci" {
  project      = var.infra_project_id
  account_id   = "sa-github-ci"
  display_name = "GitHub Actions CI/CD Service Account"
}

resource "google_service_account_iam_member" "github_wif_user" {
  service_account_id = google_service_account.github_ci.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repo}"
}

# Grant CI account push rights to Artifact Registry only (least privilege)
resource "google_artifact_registry_repository_iam_member" "ci_docker_writer" {
  project    = var.infra_project_id
  location   = var.region
  repository = google_artifact_registry_repository.docker.name
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${google_service_account.github_ci.email}"
}

