terraform {
  required_version = ">= 1.8.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

provider "google" {
  billing_project       = "infra-platform-518415"
  user_project_override = true
}

variable "org_id" {
  type = string # From: gcloud organizations list
}

variable "billing_account" {
  type = string # From: gcloud billing accounts list
}

# 1. Create the 4 top-level Folders under kubegrid.in
locals {
  folders = toset([
    "fldr-bootstrap",
    "fldr-shared",
    "fldr-data-ml",
    "fldr-workloads",
  ])

  projects = {
    "prj-kubegrid-net-host" = {
      name   = "KubeGrid Network Host"
      folder = "fldr-shared"
      apis   = ["compute.googleapis.com", "dns.googleapis.com", "servicenetworking.googleapis.com", "container.googleapis.com"]
    }
    "prj-kubegrid-data-prod" = {
      name   = "KubeGrid Data and MLOps"
      folder = "fldr-data-ml"
      apis   = ["sqladmin.googleapis.com", "bigquery.googleapis.com", "storage.googleapis.com", "servicenetworking.googleapis.com"]
    }
    "prj-kubegrid-gke-dev" = {
      name   = "KubeGrid GKE Dev"
      folder = "fldr-workloads"
      apis   = ["compute.googleapis.com", "container.googleapis.com", "secretmanager.googleapis.com", "artifactregistry.googleapis.com"]
    }
    "prj-kubegrid-gke-prod" = {
      name   = "KubeGrid GKE Prod"
      folder = "fldr-workloads"
      apis   = ["compute.googleapis.com", "container.googleapis.com", "secretmanager.googleapis.com", "artifactregistry.googleapis.com", "container.googleapis.com"]
    }
  }
}

resource "google_folder" "this" {
  for_each     = local.folders
  display_name = each.key
  parent       = "organizations/${var.org_id}"
}

# 2. Create the 4 Service Projects inside their respective Folders
resource "google_project" "this" {
  for_each            = local.projects
  project_id          = each.key
  name                = each.value.name
  folder_id           = google_folder.this[each.value.folder].folder_id
  billing_account     = var.billing_account
  auto_create_network = false

  lifecycle {
    prevent_destroy = true
  }
}

# 3. Enable core APIs per project
resource "google_project_service" "apis" {
  for_each = merge([
    for proj_id, cfg in local.projects : {
      for api in toset(cfg.apis) : "${proj_id}/${api}" => {
        project = proj_id
        api     = api
      }
    }
  ]...)

  project            = google_project.this[each.value.project].project_id
  service            = each.value.api
  disable_on_destroy = false
}

output "folder_ids" {
  value = { for k, v in google_folder.this : k => v.folder_id }
}

