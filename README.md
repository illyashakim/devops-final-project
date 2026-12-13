# DevOps Bootcamp — Final Project

🌐 **Language:** **English** | [Bahasa Melayu](README.ms.md)

An end-to-end cloud infrastructure, container deployment, zero-SSH configuration management, and observability project built on **AWS (`ap-southeast-1`)**, **Terraform**, **Ansible**, **Docker**, **Prometheus**, **Grafana**, **Cloudflare**, and **GitHub Actions**.

---

## Live Project URLs

| Resource | URL | Notes |
| --- | --- | --- |
| **Web Application** | https://web.illyashakim.my | `Infratify/ship` 3D web app served via Docker + Cloudflare Proxy |
| **Monitoring (Grafana)** | https://monitoring.illyashakim.my | Private Grafana exposed securely via Cloudflare Tunnel (zero open inbound ports) |
| **SRE Dashboard** | https://monitoring.illyashakim.my/d/devops-web-server-monitoring | 21-panel Golden Signals & EC2 infrastructure dashboard |
| **GitHub Repository** | https://github.com/illyashakim/devops-final-project | Public repo (`app/`, `terraform/`, `ansible/`, `.github/workflows/`) |
| **Project Docs (GitHub Pages)** | https://docs.illyashakim.my | Auto-published from `README.md` & `README.ms.md` via GitHub Actions |

---

## Architecture Overview

```mermaid
flowchart LR
    User["Internet User"] -->|HTTPS| CFWeb["Cloudflare Proxy<br/>web.illyashakim.my<br/>(SSL Flexible Rule)"]
    User -->|HTTPS| CFMon["Cloudflare Tunnel<br/>monitoring.illyashakim.my"]

    subgraph AWS["AWS ap-southeast-1 — devops-vpc (10.0.0.0/24)"]
        subgraph Pub["Public Subnet (10.0.0.0/25)"]
            IGW["Internet Gateway"]
            NAT["NAT Gateway"]
            Web["Web Server (10.0.0.5)<br/>EIP: 18.140.151.229<br/>Docker: ship-web-app (:80)<br/>node_exporter (:9100)"]
        end

        subgraph Priv["Private Subnet (10.0.0.128/25)"]
            Ctrl["Ansible Controller (10.0.0.135)<br/>Ansible over AWS SSM<br/>(Zero Port 22)"]
            Mon["Monitoring Server (10.0.0.136)<br/>Prometheus (:9090)<br/>Blackbox Exporter (:9115)<br/>Grafana (:3000) + cloudflared"]
        end

        S3State["S3 Remote State<br/>devops-bootcamp-terraform-illyashakim"]
        S3SSM["S3 SSM Transfer Bucket<br/>devops-bootcamp-ansible-ssm-illyashakim"]
        ECR["Private AWS ECR<br/>devops-bootcamp/final-project-illyashakim"]
        SSM["AWS Systems Manager<br/>Session Manager + Parameter Store"]
    end

    CFWeb -->|HTTP :80| IGW --> Web
    Mon -->|Outbound Tunnel via NAT| NAT --> IGW --> CFMon
    Mon -->|Scrape :9100 & Probe :80| Web
    Ctrl -.->|Ansible over SSM| SSM -.-> Web
    Ctrl -.->|Ansible over SSM| SSM -.-> Mon
    Web -.->|IAM Role Pull| ECR
    Ctrl -.->|Payload Transfer| S3SSM
```

---

## Key Components & Security Design

### 1. Network & Compute (Terraform — 30%)
- **Remote State:** S3 bucket `devops-bootcamp-terraform-illyashakim` (`key = "final-project/terraform.tfstate"`, `use_lockfile = true`).
- **VPC:** `devops-vpc` (`10.0.0.0/24`) in `ap-southeast-1a`.
  - **Public Subnet (`devops-public-subnet`, `10.0.0.0/25`):** `web-server` (`10.0.0.5` + Elastic IP `18.140.151.229`), Internet Gateway (`devops-igw`), NAT Gateway (`devops-ngw`).
  - **Private Subnet (`devops-private-subnet`, `10.0.0.128/25`):** `ansible-controller` (`10.0.0.135`) and `monitoring-server` (`10.0.0.136`).
- **Security Groups (Zero SSH / Port 22):**
  - `devops-public-sg`: Inbound TCP `80` from `0.0.0.0/0`, Inbound TCP `9100` from `10.0.0.136/32` (**monitoring server only**). No port 22.
  - `devops-private-sg`: **Zero inbound rules.** All Ansible management runs over AWS SSM and Grafana is exposed via outbound Cloudflare Tunnel.
- **Least-Privilege IAM per Server (+2% Bonus):**
  - `devops-web-server-role`: `AmazonSSMManagedInstanceCore` + ECR pull scoped strictly to `devops-bootcamp/final-project-illyashakim` + SSM S3 transfer bucket.
  - `devops-monitoring-server-role`: `AmazonSSMManagedInstanceCore` + SSM S3 transfer bucket (no ECR access).
  - `devops-ansible-controller-role`: `AmazonSSMManagedInstanceCore` + `ssm:StartSession` scoped strictly to the web and monitoring EC2 instance ARNs + read access to the Cloudflare Tunnel token SSM `SecureString` parameter.

### 2. Application & Private ECR (`app/` — 5%)
- Cloned from `Infratify/ship` (Three.js spaceship launchpad microsite).
- Built with a **multi-stage `Dockerfile`**:
  - **Stage 1 (`node:22-alpine`):** Installs dependencies (`npm ci`), runs the pre-flight test (`npm test`), and builds production static assets (`npm run build`).
  - **Stage 2 (`nginx:1.27-alpine`):** Serves `/app/dist` on port `80` with a built-in container `HEALTHCHECK`.
- Pushed to private AWS ECR (`262325793885.dkr.ecr.ap-southeast-1.amazonaws.com/devops-bootcamp/final-project-illyashakim:latest`).

### 3. Configuration Management (`ansible/` — 25% + 3% Bonus)
- **Automated Controller Bootstrap:** Terraform `user_data` (`terraform/userdata-controller.sh.tftpl`) installs AWS CLI v2, Session Manager Plugin, Ansible (`pipx` + `boto3`/`botocore`), Galaxy roles/collections (`geerlingguy.docker`, `amazon.aws`, `community.docker`, `prometheus.prometheus`), and generates `/home/ubuntu/ansible/inventory.ini`.
- **Ansible Without Port 22 (+3% Bonus):** Connects to targets via `amazon.aws.aws_ssm` over an encrypted S3 transfer bucket with 1-day auto-expiry lifecycle rules.
- **Idempotent Playbook (`ansible/site.yml`):**
  1. Installs Docker Engine & Compose plugin via Galaxy role `geerlingguy.docker`.
  2. Installs `prometheus.prometheus.node_exporter` on `web-server:9100`, authenticates to private ECR using the EC2 IAM role, and runs `ship-web-app` on port `80`.
  3. Fetches the Cloudflare Tunnel token securely from AWS SSM Parameter Store (`no_log: true`), renders `prometheus.yml` (bind mount) and `blackbox.yml`, provisions the Grafana Prometheus datasource and 21-panel SRE dashboard, and launches Prometheus + Blackbox Exporter + Grafana (named volume `grafana-data`) + `cloudflared` via `community.docker.docker_compose_v2`.

### 4. Monitoring & Observability (20%)
- **4 Active Prometheus Targets:**
  - `node_exporter` (`10.0.0.5:9100`) — CPU, memory, disk, load, network, TCP sockets
  - `blackbox_http` (`http://10.0.0.5/` & `https://web.illyashakim.my/`) — HTTP 200 uptime, origin vs edge latency, DNS/TLS/connect/transfer phase timing, SSL certificate expiry
  - `prometheus` (`localhost:9090`) — self-monitoring scrape performance
- **Auto-Provisioned Grafana Dashboard (`Deployment Performance & Infrastructure Monitoring`):** 21 panels organized into 5 Golden Signals rows (Availability & Latency, HTTP Phase Breakdown, Compute & Saturation, Network Traffic, Storage I/O & Scrape Health).

### 5. Domain, Secure Access & CI/CD (15% + 10% + Bonuses)
- **Web Subdomain:** Proxied Cloudflare `A` record `web.illyashakim.my` → `18.140.151.229` with a per-hostname SSL Flexible Configuration Rule.
- **Monitoring Subdomain:** Cloudflare Tunnel (`devops-monitoring-illyashakim`) routing `monitoring.illyashakim.my` → `http://grafana:3000` with zero inbound ports on `monitoring-server`.
- **GitHub Actions CI/CD:**
  - `.github/workflows/pages.yml` — Automatically renders and deploys `README.md` (English) and `README.ms.md` (Bahasa Melayu) to GitHub Pages on custom domain `https://docs.illyashakim.my` (+2% bonus).
  - `.github/workflows/ci.yml` — Automatically verifies `terraform fmt -check`, `terraform validate`, `app` pre-flight build/tests, and Ansible JSON/YAML syntax on every PR and push (+2% bonus).

---

## Repository Structure

```text
final-project/
├── .github/
│   └── workflows/
│       ├── ci.yml                     # Format, validate, preflight, and syntax checks
│       └── pages.yml                  # Auto-publish bilingual docs to GitHub Pages
├── app/
│   ├── Dockerfile                     # Multi-stage Node 22 -> Nginx 1.27 Alpine
│   ├── .dockerignore
│   ├── ship.config.json               # Ship customization config
│   └── src/                           # Infratify/ship Three.js web app
├── terraform/
│   ├── providers.tf                   # AWS ~> 6.0, S3 remote state with use_lockfile
│   ├── variables.tf                   # Centralized IPs, CIDR, ECR, SSM parameters
│   ├── network.tf                     # VPC 10.0.0.0/24, /25 public & private subnets, IGW, NAT
│   ├── security.tf                    # Zero-SSH SGs (port 80 public, 9100 from 10.0.0.136/32)
│   ├── iam.tf                         # 3 least-privilege IAM roles & instance profiles
│   ├── ssm_bucket.tf                  # Encrypted S3 bucket for Ansible SSM file transfers
│   ├── ec2.tf                         # Web, Monitoring, and auto-bootstrapped Controller EC2s
│   ├── userdata-controller.sh.tftpl   # Controller bootstrap template
│   ├── inventory.tf                   # Generates ../ansible/inventory.ini
│   └── outputs.tf                     # IPs, SSM bucket, and aws ssm start-session commands
├── ansible/
│   ├── ansible.cfg                    # SSM-ready Ansible configuration
│   ├── requirements.yml               # Galaxy collections & geerlingguy.docker role
│   ├── site.yml                       # Idempotent master playbook
│   ├── group_vars/all.yml             # Centralized ECR & monitoring variables
│   ├── templates/
│   │   ├── compose.yaml.j2            # Prometheus, Blackbox, Grafana, cloudflared stack
│   │   ├── prometheus.yml.j2          # Dynamic scrape targets
│   │   ├── blackbox.yml.j2            # HTTP 2xx probe module
│   │   └── grafana-datasource.yml.j2  # Auto-provisioned Prometheus datasource
│   └── files/
│       ├── grafana-dashboard-provider.yml
│       └── web-server-dashboard.json  # 21-panel Golden Signals dashboard
├── README.md                          # Documentation (Simple English)
└── README.ms.md                       # Documentation (Bahasa Melayu)
```

---

## Step-by-Step Deployment Guide

### Prerequisites
- AWS CLI configured for `ap-southeast-1` with S3 state bucket `devops-bootcamp-terraform-illyashakim` and ECR repo `devops-bootcamp/final-project-illyashakim`.
- Terraform `>= 1.15`, Docker, and an SSH public key at `~/.ssh/id_ed25519.pub`.
- Cloudflare Tunnel token stored as an AWS SSM `SecureString` parameter at `/devops-final-project/cloudflare-tunnel-token`.

### Step 1 — Provision AWS Infrastructure with Terraform
```bash
cd terraform
terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
```
Verify zero drift:
```bash
terraform plan -detailed-exitcode
# Exit code 0: No changes. Your infrastructure matches the configuration.
```

### Step 2 — Build & Push the Multi-Stage App Image to ECR
```bash
cd app
ECR_URI=262325793885.dkr.ecr.ap-southeast-1.amazonaws.com/devops-bootcamp/final-project-illyashakim

docker build --platform linux/amd64 -t "$ECR_URI:latest" -t "$ECR_URI:ship-v1" .
aws ecr get-login-password --region ap-southeast-1 \
  | docker login --username AWS --password-stdin 262325793885.dkr.ecr.ap-southeast-1.amazonaws.com
docker push "$ECR_URI:latest"
docker push "$ECR_URI:ship-v1"
```

### Step 3 — Run Ansible Playbooks from Ansible Controller (Over SSM)
Connect to `ansible-controller` using the SSM command from `terraform output ssm_commands`:
```bash
aws ssm start-session --target <ansible-controller-instance-id>
sudo su - ubuntu
cd ~/ansible

# Verify connectivity to both targets over AWS SSM (no port 22)
ansible targets -m ping

# Run the master playbook
ansible-playbook site.yml

# Re-run to verify idempotency (expected: changed=0, failed=0)
ansible-playbook site.yml
```

### Step 4 — Verify Live Services
```bash
# Public Web App over Cloudflare HTTPS
curl -I https://web.illyashakim.my

# Grafana health over Cloudflare Tunnel
curl -s https://monitoring.illyashakim.my/api/health
```

### Step 5 — FinOps Cleanup (When Done Testing)
```bash
cd terraform
terraform destroy
```

---

## Verification Results

### 1. Ansible SSM Ping & Idempotency (Second Run)
```text
monitoring-server | SUCCESS => {"changed": false, "ping": "pong"}
web-server        | SUCCESS => {"changed": false, "ping": "pong"}

PLAY RECAP *********************************************************************
monitoring-server : ok=25   changed=0    unreachable=0    failed=0    skipped=12
web-server        : ok=50   changed=0    unreachable=0    failed=0    skipped=27
```

### 2. Prometheus Active Targets & Live Metrics
```text
=== ACTIVE TARGETS ===
  blackbox_http   http://10.0.0.5/                    health=up
  blackbox_http   https://web.illyashakim.my/         health=up
  node_exporter   10.0.0.5:9100                       health=up
  prometheus      localhost:9090                      health=up

=== LIVE DASHBOARD QUERIES ===
  HTTPS probe_success      -> 1.0 (UP 200)
  Origin probe_success     -> 1.0 (UP 200)
  HTTPS latency (ms)       -> 74.19 ms
  Origin latency (ms)      -> 1.47 ms
  SSL cert days left       -> 41.29 days
  CPU busy %               -> 0.64 %
  Memory used %            -> 44.64 %
  Disk used %              -> 45.93 %
```

### 3. Live Endpoints
- `https://web.illyashakim.my` → `HTTP/2 200` (`server: cloudflare`, Three.js `Ship — Launchpad`)
- `https://monitoring.illyashakim.my/api/health` → `{"database": "ok", "version": "13.4.0"}`
