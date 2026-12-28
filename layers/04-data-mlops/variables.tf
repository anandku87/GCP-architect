variable "data_project_id" {
  type    = string
  default = "prj-kubegrid-data-prod"
}

variable "net_host_project_id" {
  type    = string
  default = "prj-kubegrid-net-host"
}

variable "shared_vpc_name" {
  type    = string
  default = "vpc-kubegrid-shared"
}

variable "region" {
  type    = string
  default = "asia-south1"
}

variable "model_bucket_name" {
  description = "Globally unique GCS bucket name for ML model weights and artifacts"
  type        = string
  default     = "kubegrid-ml-models-518415"
}

variable "enable_cloud_sql" {
  description = "Set true only when actively testing DB/MLflow to avoid 24/7 Cloud SQL charges"
  type        = bool
  default     = false
}

variable "cloud_sql_tier" {
  type    = string
  default = "db-f1-micro"
}

