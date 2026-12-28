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
  project               = var.host_project_id
  region                = var.region
  billing_project       = "infra-platform-518415"
  user_project_override = true
}

