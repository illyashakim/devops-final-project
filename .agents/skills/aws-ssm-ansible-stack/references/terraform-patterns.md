# Terraform Patterns & Reference Config

All examples use placeholders (`<project-name>`, `<aws-region>`, etc.) — never hardcode account IDs, emails, domains, or tokens.

## 1. Remote State Backend (`providers.tf`)

```hcl
terraform {
  required_version = ">= 1.15"
  required_providers {
    aws   = { source = "hashicorp/aws", version = "~> 6.0" }
    local = { source = "hashicorp/local", version = "~> 2.5" }
  }

  backend "s3" {
    bucket       = "<s3-state-bucket>"
    key          = "<project-name>/terraform.tfstate"
    region       = "<aws-region>"
    use_lockfile = true
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_caller_identity" "current" {}
```

## 2. Encrypted S3 Transfer Bucket for Ansible SSM (`ssm_bucket.tf`)

`amazon.aws.aws_ssm` transfers module payloads via S3. Always encrypt, block public access, expire objects after 1 day, and enable `force_destroy = true` for clean FinOps teardown.

```hcl
resource "aws_s3_bucket" "ansible_ssm" {
  bucket        = var.ansible_ssm_bucket_name
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "ansible_ssm" {
  bucket                  = aws_s3_bucket.ansible_ssm.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "ansible_ssm" {
  bucket = aws_s3_bucket.ansible_ssm.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "ansible_ssm" {
  bucket = aws_s3_bucket.ansible_ssm.id
  rule {
    id     = "expire-ansible-ssm-temp-files"
    status = "Enabled"
    filter {}
    expiration { days = 1 }
    abort_incomplete_multipart_upload { days_after_initiation = 1 }
  }
}
```

## 3. Zero-SSH Security Groups (`security.tf`)

Always set `use_name_prefix = true` so replacing or refactoring security groups never hits `InvalidGroup.Duplicate`.

- **Public SG (web server):**
  - `http`: TCP `80` from `0.0.0.0/0`
  - `node_exporter_monitoring`: TCP `9100` from `"${var.monitoring_private_ip}/32"` only
  - Egress: `-1` to `0.0.0.0/0`
- **Private SG (controller + monitoring):**
  - `ingress_rules = {}` (zero inbound ports)
  - Egress: `-1` to `0.0.0.0/0`

## 4. Least-Privilege IAM per Server (`iam.tf`)

| Server Role | Managed Policy | Scoped Inline Policies |
| --- | --- | --- |
| `web-server` | `AmazonSSMManagedInstanceCore` | ECR pull on `var.ecr_repo_arn` + S3 RW/Delete on `ansible_ssm` bucket |
| `monitoring-server` | `AmazonSSMManagedInstanceCore` | S3 RW/Delete on `ansible_ssm` bucket only (no ECR) |
| `ansible-controller` | `AmazonSSMManagedInstanceCore` | S3 RW/Delete on `ansible_ssm` bucket + `ssm:StartSession` on target instance ARNs + `ssm:GetParameter` on tunnel token param |

**Critical `StartSession` ARN detail:** Include **both** the AWS-owned (`::document/`) and account-qualified (`:${account_id}:document/`) `SSM-SessionManagerRunShell` ARNs:

```hcl
Resource = [
  "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:instance/${module.web_server.id}",
  "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:instance/${module.monitoring_server.id}",
  "arn:aws:ssm:${var.aws_region}::document/SSM-SessionManagerRunShell",
  "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:document/SSM-SessionManagerRunShell"
]
```

**Avoid Terraform dependency cycles:** Define `controller_ssm_targets` as a separate `aws_iam_role_policy` resource (not inline inside `aws_iam_role`) so `module.ansible_controller` can attach the instance profile while `controller_ssm_targets` references `module.web_server.id` and `module.monitoring_server.id`.

## 5. Controller `user_data` Bootstrap (`userdata-controller.sh.tftpl`)

Key steps on Ubuntu 24.04 (`set -euo pipefail`, log to `/var/log/userdata-controller.log`):
1. Install `git`, `curl`, `unzip`, `jq`, `python3`, `python3-pip`, `python3-venv`, `pipx`.
2. Install **AWS CLI v2** (`awscliv2.zip`).
3. Install **AWS Session Manager Plugin** (`session-manager-plugin.deb`).
4. Install Ansible as `ubuntu` via `pipx` and **inject `boto3` and `botocore`** into the Ansible venv:
   ```bash
   sudo -u ubuntu -H bash -lc '
     pipx install --include-deps ansible
     pipx inject ansible boto3 botocore
     pipx ensurepath
   '
   for bin in ansible ansible-playbook ansible-galaxy ansible-inventory ansible-config ansible-vault; do
     [ -x "/home/ubuntu/.local/bin/$bin" ] && ln -sf "/home/ubuntu/.local/bin/$bin" "/usr/local/bin/$bin"
   done
   ```
5. Write `/home/ubuntu/ansible/ansible.cfg`, `/home/ubuntu/ansible/inventory.ini`, and `requirements.yml`.
6. Install Galaxy collections (`amazon.aws`, `community.docker`, `prometheus.prometheus`) and role (`geerlingguy.docker`).
7. Set `chmod -R a+rX /home/ubuntu/ansible /home/ubuntu/.ansible` (no secrets inside) and write timestamp marker `/var/log/userdata-controller.done`.

Wire it into `module.ansible_controller` with `user_data_replace_on_change = true`.
