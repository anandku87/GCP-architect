variable "infra_project_id" {
  type    = string
  default = "infra-platform-518415"
}

variable "net_host_project_id" {
  type    = string
  default = "prj-kubegrid-net-host"
}

variable "region" {
  type    = string
  default = "asia-south1"
}

variable "domain_name" {
  type    = string
  default = "kubegrid.in." # Trailing dot is required by Cloud DNS
}

variable "github_repo" {
  description = "GitHub repo in format owner/repo (e.g., anandku87/GCP-architect)"
  type        = string
  default     = "anandku87/GCP-architect"
}

