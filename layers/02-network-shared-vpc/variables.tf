variable "host_project_id" {
  type    = string
  default = "prj-kubegrid-net-host"
}

variable "dev_project_id" {
  type    = string
  default = "prj-kubegrid-gke-dev"
}

variable "prod_project_id" {
  type    = string
  default = "prj-kubegrid-gke-prod"
}

variable "data_project_id" {
  type    = string
  default = "prj-kubegrid-data-prod"
}

variable "region" {
  type    = string
  default = "asia-south1"
}

variable "vpc_name" {
  type    = string
  default = "vpc-kubegrid-shared"
}

variable "dev_master_cidr" {
  type    = string
  default = "172.16.0.0/28"
}

variable "prod_master_cidr" {
  type    = string
  default = "172.16.0.16/28"
}

