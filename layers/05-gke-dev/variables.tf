variable "dev_project_id" {
  type    = string
  default = "prj-kubegrid-gke-dev"
}

variable "net_host_project_id" {
  type    = string
  default = "prj-kubegrid-net-host"
}

variable "infra_project_id" {
  type    = string
  default = "infra-platform-518415"
}

variable "region" {
  type    = string
  default = "asia-south1"
}

variable "zone" {
  description = "Single zone qualifies for GCP's free GKE control-plane tier"
  type        = string
  default     = "asia-south1-a"
}

variable "cluster_name" {
  type    = string
  default = "gke-kubegrid-dev"
}

variable "machine_type" {
  type    = string
  default = "e2-standard-2"
}

variable "node_count" {
  description = "Set to 0 to pause worker node billing when not actively testing"
  type        = number
  default     = 1
}

variable "max_nodes" {
  type    = number
  default = 3
}

variable "gke_security_group" {
  type    = string
  default = "gke-security-groups@kubegrid.in"
}

variable "master_authorized_cidr" {
  description = "Restrict Kubernetes API access (tighten to your Codespaces/office IP in prod)"
  type        = string
  default     = "0.0.0.0/0"
}

