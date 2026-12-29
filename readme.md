# KubeGrid GCP Landing Zone & AI/MLOps Platform

This repository contains the **Terraform** code for the **`kubegrid.in`** enterprise Google Cloud Platform (GCP) landing zone in **`asia-south1` (Mumbai)**.

It is designed as a clean, multi-project foundation for hosting **Kubernetes (GKE)**, **DevOps/GitOps tooling**, **managed data services (Cloud SQL & BigQuery)**, and **AI/MLOps model serving** workloads.

<img width="1344" height="756" alt="image" src="https://github.com/user-attachments/assets/fa06c6ba-3fa4-4421-8634-5977bd94f288" />


---

## Architecture in Simple Terms

Everything is separated into **4 folders** so teams, costs, and security rules stay isolated:

| Folder | Project ID | What Lives Here |
| :--- | :--- | :--- |
| **`fldr-bootstrap`** | `infra-platform-518415` | Terraform API quota project, Artifact Registry (`kubegrid-docker`, `kubegrid-python`), GitHub Actions WIF, Secret Manager |
| **`fldr-shared`** | `prj-kubegrid-net-host` | Central Shared VPC (`vpc-kubegrid-shared`), subnets, Cloud NAT, firewall rules, Cloud DNS (`kubegrid.in`) |
| **`fldr-data-ml`** | `prj-kubegrid-data-prod` | BigQuery (`kubegrid_mlops`), GCS model bucket (`kubegrid-ml-models-518415`), private Cloud SQL (toggled off when idle) |
| **`fldr-workloads`** | `prj-kubegrid-gke-dev` | Private Dev GKE cluster for testing and Spot workloads (planned) |
| **`fldr-workloads`** | `prj-kubegrid-gke-prod` | Private Prod GKE cluster for HA apps, GitOps, and AI model serving (planned) |

**How traffic flows:**

* **Public traffic** enters only through a managed Load Balancer (in front of Traefik). Worker nodes and databases never get public IPs.
* **Outbound internet** from private GKE nodes goes through a single **Cloud Router + Cloud NAT**.
* **Google APIs** (Artifact Registry, BigQuery, Secret Manager, GCS) are reached privately via **Private Google Access**.
* **Databases (Cloud SQL)** connect privately over **Private Service Access (`10.0.10.0/24`)**.

---

## Network & IP Plan (`vpc-kubegrid-shared`)

All IP ranges are non-overlapping so environments can scale without address conflicts.

| Purpose | Subnet / Range Name | CIDR Block | Notes |
| :--- | :--- | :--- | :--- |
| Shared Ops / Bastion | `snet-shared-mgmt` | `10.0.0.0/24` | Private Google Access enabled |
| Regional Proxy Subnet | `snet-shared-proxy` | `10.0.2.0/23` | Used for regional Envoy L7 Load Balancers |
| Cloud SQL Peering | `psa-managed-services` | `10.0.10.0/24` | Private Service Access for managed DBs |
| Dev GKE Nodes | `snet-dev-gke-nodes` | `10.10.0.0/24` | Primary node & internal LB range |
| Dev GKE Services | `dev-gke-services` | `10.10.16.0/22` | Kubernetes ClusterIP services |
| Dev GKE Pods | `dev-gke-pods` | `10.10.64.0/19` | Secondary pod range |
| Dev Control Plane | *(Peered GKE Master)* | `172.16.0.0/28` | Private GKE API endpoint |
| Prod GKE Nodes | `snet-prod-gke-nodes` | `10.20.0.0/22` | Primary node & internal LB range |
| Prod GKE Services | `prod-gke-services` | `10.20.16.0/20` | Kubernetes ClusterIP services |
| Prod GKE Pods | `prod-gke-pods` | `10.20.128.0/17` | Secondary pod range |
| Prod Control Plane | *(Peered GKE Master)* | `172.16.0.16/28` | Private GKE API endpoint |

**Firewall Rules Configured:**

* **IAP SSH:** Allows SSH (`tcp/22`) only from Google's IAP range (`35.235.240.0/20`).
* **Health Checks:** Allows GCP Load Balancer probes (`35.191.0.0/16`, `130.211.0.0/22`).
* **GKE Webhooks:** Allows Dev and Prod private control planes (`/28`) to reach node admission webhooks on ports `8443`, `9443`, and `10260`.

---

## Repository Layers & Progress

Each folder inside `layers/` manages one domain with its own Terraform state so changes stay small and safe.

| Layer | Status | What It Provisions |
| :--- | :--- | :--- |
| `layers/01-org-foundation` | **Completed** | 4 Folders, 4 Service Projects, and core GCP APIs |
| `layers/02-network-shared-vpc` | **Completed** | Shared VPC, subnets, Cloud NAT, PSA, firewalls, GKE subnet IAM |
| `layers/03-shared-services` | **Completed** | Artifact Registry (`kubegrid-docker`, `kubegrid-python`), Cloud DNS (`kubegrid-in-public`), GitHub Actions WIF (`sa-github-ci`) |
| `layers/04-data-mlops` | **Completed** | BigQuery (`kubegrid_mlops`), GCS model bucket (`kubegrid-ml-models-518415`), private Cloud SQL PostgreSQL 16 (behind `enable_cloud_sql = false`) |
| `layers/05-gke-dev` | **Completed** | Private zonal Dev GKE cluster (free control plane tier, Spot pool, Dataplane V2, Workload Identity) |
| `layers/06-gke-prod` | Planned | Private Prod GKE cluster (HA system pool, GPU inference pool) |

**Kubernetes Add-ons (deployed later via ArgoCD GitOps):**

* **Ingress / Load Balancer:** Traefik + `cert-manager`
* **CD:** ArgoCD
* **Monitoring:** `kube-prometheus-stack`
* **Logging:** EFK stack (Fluent Bit + Elasticsearch + Kibana)

---

## Cost-Control Notes

* **Layers `01`–`04` (Current Idle State):** Near-zero cost. Cloud SQL is gated behind `enable_cloud_sql = false` so it incurs no 24/7 charges while idle.
* **Toggle Cloud SQL when testing MLflow:**

  ```bash
  cd layers/04-data-mlops
  terraform apply -var="enable_cloud_sql=true"   # Turn ON
  terraform apply -var="enable_cloud_sql=false"  # Turn OFF (back to ₹0)
  ```
* **GKE Control Plane:** GCP waives the fee for the first zonal or Autopilot cluster per billing account. Keep Dev as a zonal cluster on Spot VMs during learning.

---

## How to Run (Using GitHub Codespaces)

1. Open this repository in **GitHub Codespaces** (uses `.devcontainer` with Terraform, `gcloud`, `kubectl`, and `helm`).
2. Authenticate your `@kubegrid.in` account:

   ```bash
   gcloud auth login --no-launch-browser
   gcloud auth application-default login --no-launch-browser
   gcloud config set project infra-platform-518415
   gcloud config set billing/quota_project infra-platform-518415
   gcloud auth application-default set-quota-project infra-platform-518415
   ```
3. Run any layer in order:

   ```bash
   cd layers/04-data-mlops
   terraform init
   terraform validate
   terraform plan
   terraform apply
   ```

---

## Team Safety Rules

* **Never commit** `*.tfstate*`, `*.tfplan`, or `*.tfvars` files with sensitive IDs.
* **Always commit** `.terraform.lock.hcl` so everyone uses the same provider versions.
* **Use your daily `@kubegrid.in` account** for normal work. Keep `superadmin@kubegrid.in` for break-glass recovery only.

---

## Verify Deployed Resources (`gcloud` CLI)

Run these commands in Codespaces to confirm every resource across Layers `01`–`04`:

```bash
# Layer 1: Folders & Projects
gcloud resource-manager folders list --organization=<ORG_ID>
gcloud projects list --filter="projectId:(infra-platform-518415 OR prj-kubegrid)"

# Layer 2: Shared VPC, Subnets, NAT, PSA & Firewalls
gcloud compute shared-vpc list-associated-resources prj-kubegrid-net-host
gcloud compute networks subnets list --project=prj-kubegrid-net-host --network=vpc-kubegrid-shared
gcloud compute routers nats list --project=prj-kubegrid-net-host --router=rtr-kubegrid-nat --region=asia-south1
gcloud compute addresses list --project=prj-kubegrid-net-host --global
gcloud services vpc-peerings list --project=prj-kubegrid-net-host --network=vpc-kubegrid-shared
gcloud compute firewall-rules list --project=prj-kubegrid-net-host --filter="network:vpc-kubegrid-shared"

# Layer 3: Artifact Registry, Cloud DNS & GitHub WIF
gcloud artifacts repositories list --project=infra-platform-518415 --location=asia-south1
gcloud dns managed-zones list --project=prj-kubegrid-net-host
gcloud dns managed-zones describe kubegrid-in-public --project=prj-kubegrid-net-host --format="value(nameServers)"
gcloud iam workload-identity-pools list --project=infra-platform-518415 --location=global
gcloud iam service-accounts list --project=infra-platform-518415 --filter="email:sa-github-ci"

# Layer 4: BigQuery, GCS Model Bucket & Cloud SQL
bq ls --project_id=prj-kubegrid-data-prod
gcloud storage buckets list --project=prj-kubegrid-data-prod
gcloud sql instances list --project=prj-kubegrid-data-prod
```
