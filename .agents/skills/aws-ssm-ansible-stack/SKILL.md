---
name: aws-ssm-ansible-stack
description: >-
  End-to-end production-grade runbook for provisioning and operating a 3-tier
  AWS VPC stack using Terraform, zero-SSH Ansible over AWS Systems Manager
  (SSM), Docker/ECR multi-stage app deployment, Prometheus + Blackbox Exporter
  + Grafana monitoring, Cloudflare DNS & Tunnel, and bilingual GitHub Pages
  CI/CD. Use when the user asks to deploy, bootstrap, migrate, monitor, or tear
  down an AWS + Terraform + Ansible SSM + Cloudflare stack following least-privilege
  and FinOps best practices.
---

# AWS + Terraform + Zero-SSH Ansible (SSM) + Cloudflare Stack

Use this skill to stand up, automate, monitor, verify, and cleanly destroy a
3-server AWS infrastructure with **zero open SSH (port 22)**, **zero SSH private
keys**, **least-privilege IAM per server**, **idempotent Ansible playbooks**,
**Cloudflare Tunnel**, and **automated GitHub Pages documentation**.

## Required Inputs (Ask Before Executing)

Collect or confirm these placeholders — never hardcode secrets or personal values:

| Placeholder | Example | Notes |
| --- | --- | --- |
| `<project-name>` | `my-devops-project` | Tag & resource naming prefix |
| `<aws-region>` | `ap-southeast-1` | Target AWS region |
| `<az>` | `ap-southeast-1a` | Target Availability Zone |
| `<aws-account-id>` | `123456789012` | Retrieved dynamically via `data.aws_caller_identity` |
| `<s3-state-bucket>` | `<project>-tf-state` | Pre-existing S3 bucket for Terraform remote state |
| `<s3-ssm-bucket>` | `<project>-ansible-ssm` | Dedicated encrypted S3 bucket for Ansible SSM transfers |
| `<ecr-repo>` | `<project>/web-app` | Private AWS ECR repository name |
| `<domain>` | `example.com` | Active Cloudflare zone (`web.<domain>`, `monitoring.<domain>`, `docs.<domain>`) |
| `<repo-url>` | `https://github.com/<org>/<repo>.git` | Git repository URL |
| `<ssm-tunnel-param>` | `/<project>/cloudflare-tunnel-token` | AWS SSM `SecureString` parameter path |

## Target Architecture

```text
Internet
  ├── HTTPS → Cloudflare Proxy (web.<domain>, SSL Flexible rule) → EIP → Web Server (10.0.0.5)
  │                                                                        ├── app container (:80)
  │                                                                        └── node_exporter (:9100, from 10.0.0.136/32 only)
  └── HTTPS → Cloudflare Tunnel (monitoring.<domain>) ←─── NAT GW ─── Monitoring Server (10.0.0.136)
                                                                           ├── prometheus (:9090, bind-mount config)
                                                                           ├── blackbox-exporter (:9115, HTTP probes)
                                                                           ├── grafana (:3000, named volume)
                                                                           └── cloudflared (outbound only, 0 inbound ports)

Ansible Controller (10.0.0.135, private subnet, auto-bootstrapped via user_data)
  └── Ansible (amazon.aws.aws_ssm) → AWS SSM + encrypted S3 transfer bucket → Web & Monitoring targets
```

## Git Branching Convention

- Never apply untested changes directly to `main`.
- Create a phase branch (e.g. `git checkout -b phase2-ansible-controller`),
  apply, verify end-to-end, commit & push, then merge into `main` with `--no-ff`.
- Keep `.terraform/`, `*.tfstate*`, `tfplan`, `*.tfplan`, `*.tfvars`, `inventory.ini`,
  `.env`, `*.retry`, and `_site/` in `.gitignore`.

## Reference Files (Load On Demand)

- **Terraform modules, IAM, SGs, S3 bucket, `user_data`:**
  [terraform-patterns.md](./references/terraform-patterns.md)
- **Ansible SSM inventory, idempotent playbooks, Prometheus/Blackbox/Grafana/cloudflared:**
  [ansible-monitoring-patterns.md](./references/ansible-monitoring-patterns.md)
- **Real-world gotchas & troubleshooting (read before debugging failures):**
  [troubleshooting-gotchas.md](./references/troubleshooting-gotchas.md)

## Execution Workflow

### Phase 1 — Infrastructure & Controller Bootstrap (Terraform)

1. Read [terraform-patterns.md](./references/terraform-patterns.md).
2. Configure `terraform/`:
   - `providers.tf`: S3 remote state with `use_lockfile = true`.
   - `network.tf`: VPC `10.0.0.0/24`, public subnet `10.0.0.0/25`, private subnet `10.0.0.128/25`, IGW, single NAT Gateway.
   - `security.tf`: `use_name_prefix = true` on `terraform-aws-modules/security-group/aws`.
     - Public SG: TCP `80` (`0.0.0.0/0`), TCP `9100` (`10.0.0.136/32` only). **No port 22.**
     - Private SG: `ingress_rules = {}` (**zero inbound ports**).
   - `ssm_bucket.tf`: Private AES-256 encrypted S3 bucket with public access block, 1-day expiration lifecycle, and `force_destroy = true`.
   - `iam.tf`: Separate least-privilege IAM role & instance profile per server (web, monitoring, controller).
   - `ec2.tf` + `userdata-controller.sh.tftpl`: Wire `user_data = templatefile(...)` and `user_data_replace_on_change = true` on `ansible_controller`.
   - `inventory.tf` + `outputs.tf`: Generate `../ansible/inventory.ini` using EC2 instance IDs for `ansible_host` plus `private_ip` host vars.
3. Validate and apply:
   ```bash
   cd terraform
   terraform init && terraform fmt -check && terraform validate
   terraform plan
   terraform apply
   ```
4. **Verify:**
   - All 3 instances show `Online` in `aws ssm describe-instance-information`.
   - `/var/log/userdata-controller.done` exists on `ansible-controller`.
   - From `ansible-controller` (`sudo su - ubuntu && cd ~/ansible`):
     ```bash
     ansible targets -m ping
     ansible targets -b -m ansible.builtin.command -a "whoami"
     ```
     Both hosts must return `pong` and `root`.
   - `terraform plan -detailed-exitcode` exits `0`.

### Phase 2 — Multi-Stage Container Image & Private ECR

1. Place application source in `app/` with a multi-stage `Dockerfile` (builder stage running tests & build → minimal runtime stage on port `80` with `HEALTHCHECK`) and `.dockerignore`.
2. Build for `linux/amd64` and push to ECR:
   ```bash
   cd app
   ECR_URI="<aws-account-id>.dkr.ecr.<aws-region>.amazonaws.com/<ecr-repo>"
   docker build --platform linux/amd64 -t "$ECR_URI:latest" -t "$ECR_URI:v1" .
   aws ecr get-login-password --region "<aws-region>" \
     | docker login --username AWS --password-stdin "<aws-account-id>.dkr.ecr.<aws-region>.amazonaws.com"
   docker push "$ECR_URI:latest" && docker push "$ECR_URI:v1"
   ```

### Phase 3 — Idempotent Configuration & Monitoring (Ansible over SSM)

1. Read [ansible-monitoring-patterns.md](./references/ansible-monitoring-patterns.md).
2. Create `ansible/site.yml`, `group_vars/all.yml`, `requirements.yml`, templates (`prometheus.yml.j2`, `blackbox.yml.j2`, `compose.yaml.j2`, `grafana-datasource.yml.j2`), and provisioned Grafana dashboard JSON.
3. Sync `ansible/` (excluding local `inventory.ini`) to `ansible-controller` via the S3 SSM bucket or Git, and run from the controller:
   ```bash
   ansible-playbook --syntax-check site.yml
   ansible-playbook site.yml
   ```
4. **Verify:**
   - `curl -I http://<web-eip>` returns `HTTP/1.1 200 OK`.
   - Prometheus `/api/v1/targets` shows all 4 targets `up` (`node_exporter`, `prometheus`, origin HTTP, public HTTPS).
   - Grafana `/api/health` returns `database: ok`, named volume `grafana-data` exists, and datasource + dashboard are auto-provisioned.
   - Re-run `ansible-playbook site.yml` and confirm **idempotency**: `changed=0, failed=0` on both targets.

### Phase 4 — Cloudflare DNS & Tunnel (Zero Secrets in Git)

1. Create proxied `A` record `web.<domain>` → `<web-eip>`.
2. Add a **per-hostname** Cloudflare Configuration Rule (`http_config_settings` phase) setting `ssl: "flexible"` only when `http.host eq "web.<domain>"` (do **not** weaken zone-wide SSL `full`).
3. Create a remotely managed Cloudflare Tunnel (`config_src: "cloudflare"`) routing `monitoring.<domain>` → `http://grafana:3000` with fallback `http_status:404`, and a proxied `CNAME` `monitoring.<domain>` → `<tunnel-id>.cfargotunnel.com`.
4. Store the tunnel token in AWS SSM Parameter Store as `SecureString` at `<ssm-tunnel-param>` (never commit tokens to Git or print them in logs).
5. Grant `ssm:GetParameter` on `<ssm-tunnel-param>` only to the controller IAM role, fetch it in Ansible with `delegate_to: localhost` + `no_log: true`, write a `0600` `.env` file on the monitoring host, and run `cloudflared` in Docker Compose.
6. **Verify:**
   - Tunnel status is `healthy` with active connections.
   - `curl -I https://web.<domain>` returns `HTTP/2 200`.
   - `curl -s https://monitoring.<domain>/api/health` returns `database: ok`.

### Phase 5 — Documentation, GitHub Pages & CI Checks

1. Write `README.md` (and optional `README.ms.md` or second language) with live URLs, Mermaid architecture diagram, step-by-step guide, and verification outputs.
2. Add `.github/workflows/pages.yml` to render Markdown → HTML (with Mermaid.js) and deploy via `actions/deploy-pages@v4`. Optionally add a DNS-only `CNAME` `docs.<domain>` → `<org>.github.io` and write `_site/CNAME` for a custom domain with HTTPS enforced.
3. Add `.github/workflows/ci.yml` running `terraform fmt -check`, `terraform validate` (`-backend=false`), app tests/build, and Ansible JSON/YAML checks on every PR and push.

### Phase 6 — FinOps Cleanup (After Grading / Demo)

```bash
cd terraform
terraform destroy
terraform state list   # confirm empty
```

Confirm zero remaining running/stopped EC2 instances, NAT Gateways, and Elastic IPs in `<aws-region>`.
