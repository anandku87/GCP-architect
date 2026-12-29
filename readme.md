# KubeGrid GCP Landing Zone & AI/MLOps Platform

This repository contains the **Terraform** and **GitOps (ArgoCD)** code for the **`kubegrid.in`** enterprise Google Cloud Platform (GCP) landing zone in **`asia-south1` (Mumbai)**.

It is designed as a clean, multi-project foundation for hosting **Kubernetes (GKE)**, **API Gateway (Envoy Gateway)**, **DevOps/GitOps tooling**, **managed data services (Cloud SQL & BigQuery)**, and **AI/MLOps model serving** workloads.

---

## Architecture in Simple Terms

Everything is separated into **4 folders** so teams, costs, and security rules stay isolated:

| Folder | Project ID | What Lives Here |
| :--- | :--- | :--- |
| **`fldr-bootstrap`** | `infra-platform-518415` | Terraform API quota project, Artifact Registry (`kubegrid-docker`, `kubegrid-python`), GitHub Actions WIF, Secret Manager |
| **`fldr-shared`** | `prj-kubegrid-net-host` | Central Shared VPC (`vpc-kubegrid-shared`), subnets, Cloud NAT, firewall rules, Cloud DNS (`kubegrid.in`) |
| **`fldr-data-ml`** | `prj-kubegrid-data-prod` | BigQuery (`kubegrid_mlops`), GCS model bucket (`kubegrid-ml-models-518415`), private Cloud SQL (toggled off when idle) |
| **`fldr-workloads`** | `prj-kubegrid-gke-dev` | Live private zonal Dev GKE cluster (`gke-kubegrid-dev`, Spot CPU pool, Dataplane V2, ArgoCD, Envoy Gateway) |
| **`fldr-workloads`** | `prj-kubegrid-gke-prod` | Private Prod GKE cluster for HA apps, GitOps, and AI model serving (planned) |

**How traffic flows:**

* **Public traffic** (when enabled) enters only through a managed Load Balancer in front of **Envoy Gateway**. Worker nodes and databases never get public IPs.
* **Outbound internet** from private GKE nodes goes through a single **Cloud Router + Cloud NAT**.
* **Google APIs** (Artifact Registry, BigQuery, Secret Manager, GCS) are reached privately via **Private Google Access**.
* **Databases (Cloud SQL)** connect privately over **Private Service Access (`10.0.10.0/24`)**.

---

## Network & IP Plan (`vpc-kubegrid-shared`)

| Purpose | Subnet / Range Name | CIDR Block | Notes |
| :--- | :--- | :--- | :--- |
| Shared Ops / Bastion | `snet-shared-mgmt` | `10.0.0.0/24` | Private Google Access enabled |
| Regional Proxy Subnet | `snet-shared-proxy` | `10.0.2.0/23` | Reserved for regional Envoy L7 Load Balancers |
| Cloud SQL Peering | `psa-managed-services` | `10.0.10.0/24` | Private Service Access for managed DBs |
| Dev GKE Nodes | `snet-dev-gke-nodes` | `10.10.0.0/24` | Primary node & internal LB range |
| Dev GKE Services | `dev-gke-services` | `10.10.16.0/22` | Kubernetes ClusterIP services |
| Dev GKE Pods | `dev-gke-pods` | `10.10.64.0/19` | Secondary pod range (`max_pods_per_node = 64`) |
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

## Infrastructure Layers & Progress

Each folder inside `layers/` manages one domain with its own Terraform state so changes stay small and safe.

| Layer | Status | What It Provisions |
| :--- | :--- | :--- |
| `layers/01-org-foundation` | **Completed** | 4 Folders, 4 Service Projects, and core GCP APIs |
| `layers/02-network-shared-vpc` | **Completed** | Shared VPC, subnets, Cloud NAT, PSA, firewalls, GKE subnet IAM |
| `layers/03-shared-services` | **Completed** | Artifact Registry (`kubegrid-docker`, `kubegrid-python`), Cloud DNS (`kubegrid-in-public`), GitHub Actions WIF (`sa-github-ci`) |
| `layers/04-data-mlops` | **Completed** | BigQuery (`kubegrid_mlops`), GCS model bucket (`kubegrid-ml-models-518415`), private Cloud SQL PostgreSQL 16 (behind `enable_cloud_sql = false`) |
| `layers/05-gke-dev` | **Completed** | Private zonal GKE cluster `gke-kubegrid-dev` (`asia-south1-a`, free control plane, Dataplane V2, Spot CPU pool `np-dev-spot-cpu`, dedicated Node SA `sa-gke-dev-nodes`, Workload Identity, `gke-security-groups@kubegrid.in` RBAC) |
| `layers/06-gke-prod` | Planned | Private Prod GKE cluster (HA system pool, GPU inference pool) |

---

## GitOps & Kubernetes Platform (`gitops/`)

ArgoCD manages cluster add-ons using the **App-of-Apps** pattern with sync waves (CRDs install first in wave 1, custom resources follow in wave 2).

```text
gitops/
├── bootstrap/
│   └── root-app.yaml                   # App-of-Apps pointing to gitops/platform/
├── platform/
│   ├── 01-envoy-gateway.yaml           # Wave 1: Envoy Gateway Helm chart + CRDs
│   └── 01b-envoy-gateway-config-app.yaml # Wave 2: Syncs gitops/envoy-config/
└── envoy-config/
    └── 01b-envoy-gateway-config.yaml   # EnvoyProxy (ClusterIP), GatewayClass, Gateway, HTTPRoute
```

| Add-on | Status | Notes |
| :--- | :--- | :--- |
| **ArgoCD** | **Completed** | Bootstrapped via Helm (`server.insecure=true`, `ClusterIP`) |
| **Envoy Gateway** | **Completed** | Kubernetes Gateway API, **ClusterIP** mode (₹0 LB cost; toggle `LoadBalancer` for live DNS/TLS tests) |
| **`cert-manager`** | Planned | Automated Let's Encrypt TLS via Cloud DNS (`kubegrid-in-public`) |
| **`kube-prometheus-stack`** | Planned | Prometheus, Grafana, and Alertmanager |
| **EFK Stack** | Planned | Fluent Bit + single-node Elasticsearch + Kibana (Dev) |
| **Security & AI/MLOps** | Planned | External Secrets Operator, Kyverno, MLflow, KServe / vLLM |

---

## Cost-Control Commands

* **Scale `gke-kubegrid-dev` to 0 nodes between lab sessions (₹0 node + ₹0 free zonal control plane):**

  ```bash
  gcloud container clusters resize gke-kubegrid-dev \
    --node-pool np-dev-spot-cpu \
    --num-nodes 0 \
    --zone asia-south1-a \
    --project prj-kubegrid-gke-dev
  ```
* **Toggle Cloud SQL PostgreSQL ON/OFF in `04-data-mlops`:**

  ```bash
  cd layers/04-data-mlops
  terraform apply -var="enable_cloud_sql=true"   # Turn ON for MLflow testing
  terraform apply -var="enable_cloud_sql=false"  # Turn OFF (back to ₹0)
  ```
* **Envoy Gateway LB cost:** Keep `type: ClusterIP` in `gitops/envoy-config/01b-envoy-gateway-config.yaml` (**₹0**). Flip to `LoadBalancer` (\~**₹2/hour**) only while testing live DNS/TLS.

---

## Quick Run & Verify Commands (GitHub Codespaces)

```bash
# 1. Authenticate (refresh daily if invalid_rapt appears)
gcloud auth login --no-launch-browser
gcloud auth application-default login --no-launch-browser
gcloud config set project infra-platform-518415
gcloud config set billing/quota_project infra-platform-518415
gcloud auth application-default set-quota-project infra-platform-518415

# 2. Verify GCP foundation
gcloud resource-manager folders list --organization=<ORG_ID>
gcloud projects list --filter="projectId:(infra-platform-518415 OR prj-kubegrid)"
gcloud compute shared-vpc list-associated-resources prj-kubegrid-net-host
gcloud artifacts repositories list --project=infra-platform-518415 --location=asia-south1
gcloud dns managed-zones list --project=prj-kubegrid-net-host
bq ls --project_id=prj-kubegrid-data-prod
gcloud storage buckets list --project=prj-kubegrid-data-prod

# 3. Connect to GKE & check ArgoCD + Envoy Gateway
gcloud container clusters get-credentials gke-kubegrid-dev \
  --zone asia-south1-a \
  --project prj-kubegrid-gke-dev
kubectl get nodes -o wide
kubectl get applications -n argocd
kubectl get gateway -n envoy-gateway-system
kubectl get httproute -n argocd

# 4. Access ArgoCD UI through Envoy Gateway (ClusterIP mode)
kubectl -n envoy-gateway-system port-forward \
  svc/$(kubectl -n envoy-gateway-system get svc -l gateway.envoyproxy.io/owning-gateway-name=kubegrid-gateway -o jsonpath='{.items[0].metadata.name}') \
  8081:80
```

---

## Team Safety Rules

* **Never commit** `*.tfstate*`, `*.tfplan`, or `*.tfvars` files with sensitive IDs.
* **Always commit** `.terraform.lock.hcl` so everyone uses the same provider versions.
* **Use your daily `@kubegrid.in` account** for normal work. Keep `superadmin@kubegrid.in` for break-glass recovery only.

---

## Exact Commands Used for ArgoCD & Envoy Gateway Bootstrap

Use these commands to reproduce the GitOps bootstrap on a fresh cluster (for example, `gke-kubegrid-prod` later):

### 1. Ensure a Node Is Running & Connect

```bash
# Scale up from 0 if paused
gcloud container clusters resize gke-kubegrid-dev \
  --node-pool np-dev-spot-cpu \
  --num-nodes 1 \
  --zone asia-south1-a \
  --project prj-kubegrid-gke-dev

gcloud container clusters get-credentials gke-kubegrid-dev \
  --zone asia-south1-a \
  --project prj-kubegrid-gke-dev
kubectl get nodes -o wide
```

### 2. Install ArgoCD via Helm (One-Time Bootstrap)

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update

helm upgrade --install argocd argo/argo-cd \
  --namespace argocd \
  --create-namespace \
  --set server.service.type=ClusterIP \
  --set configs.params."server\.insecure"=true \
  --wait
```

### 3. Get Initial Admin Password & Open ArgoCD UI

```bash
# Print initial admin password (username: admin)
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d && echo

# Port-forward UI (Codespaces auto-forwards port 8080)
kubectl -n argocd port-forward svc/argocd-server 8080:80
```

### 4. Apply Root App-of-Apps (Deploys Envoy Gateway via GitOps)

```bash
# Push gitops/ manifests to the dev branch first, then:
kubectl apply -f gitops/bootstrap/root-app.yaml
kubectl get applications -n argocd -w
```

### 5. Verify & Test `HTTPRoute` Through Envoy Gateway

```bash
kubectl get gateway -n envoy-gateway-system
kubectl get httproute -n argocd

# Forward to Envoy Gateway data plane (ClusterIP mode)
kubectl -n envoy-gateway-system port-forward \
  svc/$(kubectl -n envoy-gateway-system get svc -l gateway.envoyproxy.io/owning-gateway-name=kubegrid-gateway -o jsonpath='{.items[0].metadata.name}') \
  8081:80

# In a second terminal, test routing using the Host header
curl -i -H "Host: argocd.dev.kubegrid.in" http://localhost:8081
```