# Projek Akhir — DevOps Bootcamp

🌐 **Bahasa:** [English](README.md) | **Bahasa Melayu**

Projek infrastruktur awan, pengkontenaan aplikasi, automasi konfigurasi tanpa port SSH (port 22), dan sistem pemantauan menyeluruh menggunakan **AWS (`ap-southeast-1`)**, **Terraform**, **Ansible**, **Docker**, **Prometheus**, **Grafana**, **Cloudflare**, dan **GitHub Actions**.

---

## Pautan URL Projek (Aktif)

| Komponen | URL | Penerangan |
| --- | --- | --- |
| **Aplikasi Web** | https://web.illyashakim.my | Aplikasi web 3D `Infratify/ship` melalui Docker + Cloudflare Proxy |
| **Pemantauan (Grafana)** | https://monitoring.illyashakim.my | Grafana peribadi didedahkan secara selamat melalui Cloudflare Tunnel (sifar port masuk) |
| **Dashboard SRE** | https://monitoring.illyashakim.my/d/devops-web-server-monitoring | Dashboard 21 panel *Golden Signals* & prestasi pelayan EC2 |
| **Repositori GitHub** | https://github.com/illyashakim/devops-final-project | Repositori awam (`app/`, `terraform/`, `ansible/`, `.github/workflows/`) |
| **Dokumentasi (GitHub Pages)** | https://docs.illyashakim.my | Diterbitkan automatik daripada `README.md` & `README.ms.md` melalui GitHub Actions |

---

## Seni Bina Projek

```mermaid
flowchart LR
    User["Pengguna Internet"] -->|HTTPS| CFWeb["Cloudflare Proxy<br/>web.illyashakim.my<br/>(SSL Flexible Rule)"]
    User -->|HTTPS| CFMon["Cloudflare Tunnel<br/>monitoring.illyashakim.my"]

    subgraph AWS["AWS ap-southeast-1 — devops-vpc (10.0.0.0/24)"]
        subgraph Pub["Public Subnet (10.0.0.0/25)"]
            IGW["Internet Gateway"]
            NAT["NAT Gateway"]
            Web["Web Server (10.0.0.5)<br/>EIP: 18.140.151.229<br/>Docker: ship-web-app (:80)<br/>node_exporter (:9100)"]
        end

        subgraph Priv["Private Subnet (10.0.0.128/25)"]
            Ctrl["Ansible Controller (10.0.0.135)<br/>Ansible melalui AWS SSM<br/>(Tanpa Port 22)"]
            Mon["Monitoring Server (10.0.0.136)<br/>Prometheus (:9090)<br/>Blackbox Exporter (:9115)<br/>Grafana (:3000) + cloudflared"]
        end

        S3State["S3 Remote State<br/>devops-bootcamp-terraform-illyashakim"]
        S3SSM["S3 SSM Transfer Bucket<br/>devops-bootcamp-ansible-ssm-illyashakim"]
        ECR["Private AWS ECR<br/>devops-bootcamp/final-project-illyashakim"]
        SSM["AWS Systems Manager<br/>Session Manager + Parameter Store"]
    end

    CFWeb -->|HTTP :80| IGW --> Web
    Mon -->|Tunnel Keluar melalui NAT| NAT --> IGW --> CFMon
    Mon -->|Scrape :9100 & Probe :80| Web
    Ctrl -.->|Ansible melalui SSM| SSM -.-> Web
    Ctrl -.->|Ansible melalui SSM| SSM -.-> Mon
    Web -.->|Pull guna IAM Role| ECR
    Ctrl -.->|Pemindahan Fail| S3SSM
```

---

## Komponen Utama & Reka Bentuk Keselamatan

### 1. Rangkaian & Pelayan (Terraform — 30%)
- **Backend S3:** Bucket `devops-bootcamp-terraform-illyashakim` (`key = "final-project/terraform.tfstate"`, `use_lockfile = true`).
- **VPC:** `devops-vpc` (`10.0.0.0/24`) di `ap-southeast-1a`.
  - **Public Subnet (`devops-public-subnet`, `10.0.0.0/25`):** `web-server` (`10.0.0.5` + Elastic IP `18.140.151.229`), Internet Gateway (`devops-igw`), NAT Gateway (`devops-ngw`).
  - **Private Subnet (`devops-private-subnet`, `10.0.0.128/25`):** `ansible-controller` (`10.0.0.135`) dan `monitoring-server` (`10.0.0.136`).
- **Security Group (Tanpa Port 22):**
  - `devops-public-sg`: Trafik masuk TCP `80` dari `0.0.0.0/0`, dan TCP `9100` dari `10.0.0.136/32` (**monitoring server sahaja**). Tiada port 22 dibuka.
  - `devops-private-sg`: **Sifar port masuk dibuka.** Semua konfigurasi Ansible berjalan melalui AWS SSM dan Grafana diakses melalui Cloudflare Tunnel keluar.
- **IAM Least Privilege Setiap Pelayan (+2% Bonus):**
  - `devops-web-server-role`: `AmazonSSMManagedInstanceCore` + kebenaran *pull* ECR terhad kepada `devops-bootcamp/final-project-illyashakim` + bucket S3 pemindahan SSM.
  - `devops-monitoring-server-role`: `AmazonSSMManagedInstanceCore` + bucket S3 pemindahan SSM (tiada akses ECR).
  - `devops-ansible-controller-role`: `AmazonSSMManagedInstanceCore` + `ssm:StartSession` terhad kepada ARN `web-server` dan `monitoring-server` sahaja + bacaan parameter `SecureString` bagi token Cloudflare Tunnel.

### 2. Aplikasi & Private ECR (`app/` — 5%)
- Diklon daripada repositori `Infratify/ship` (aplikasi web kapal angkasa Three.js).
- Dibina menggunakan **`Dockerfile` multi-stage**:
  - **Peringkat 1 (`node:22-alpine`):** Memasang kebergantungan (`npm ci`), menjalankan semakan pra-penerbangan (`npm test`), dan membina aset statik (`npm run build`).
  - **Peringkat 2 (`nginx:1.27-alpine`):** Menyajikan `/app/dist` pada port `80` lengkap dengan `HEALTHCHECK`.
- Ditolak ke private AWS ECR (`262325793885.dkr.ecr.ap-southeast-1.amazonaws.com/devops-bootcamp/final-project-illyashakim:latest`).

### 3. Pengurusan Konfigurasi (`ansible/` — 25% + 3% Bonus)
- **Automasi Bootstrap Controller:** Skrip Terraform `user_data` (`terraform/userdata-controller.sh.tftpl`) memasang AWS CLI v2, Session Manager Plugin, Ansible (`pipx` + `boto3`/`botocore`), peranan & koleksi Galaxy (`geerlingguy.docker`, `amazon.aws`, `community.docker`, `prometheus.prometheus`), serta menjana `/home/ubuntu/ansible/inventory.ini` secara automatik.
- **Ansible Tanpa Port 22 (+3% Bonus):** Menyambung ke pelayan sasaran melalui `amazon.aws.aws_ssm` menggunakan bucket S3 disulitkan dengan peraturan tamat tempoh 1 hari.
- **Playbook Idempoten (`ansible/site.yml`):**
  1. Memasang Docker Engine & Compose plugin melalui role Galaxy `geerlingguy.docker`.
  2. Memasang `prometheus.prometheus.node_exporter` pada `web-server:9100`, log masuk ke private ECR menggunakan IAM role EC2, dan melancarkan kontena `ship-web-app` pada port `80`.
  3. Mengambil token Cloudflare Tunnel secara selamat daripada AWS SSM Parameter Store (`no_log: true`), menjana `prometheus.yml` (*bind mount*) dan `blackbox.yml`, menyediakan sumber data Prometheus serta dashboard SRE 21 panel pada Grafana (*named volume* `grafana-data`), dan melancarkan Prometheus + Blackbox Exporter + Grafana + `cloudflared` melalui `community.docker.docker_compose_v2`.

### 4. Pemantauan & Observabiliti (20%)
- **4 Sasaran Prometheus Aktif (`UP`):**
  - `node_exporter` (`10.0.0.5:9100`) — metrik CPU, memori, disk, beban sistem, rangkaian, dan sambungan TCP
  - `blackbox_http` (`http://10.0.0.5/` & `https://web.illyashakim.my/`) — ketersediaan HTTP 200, kependaman origin vs Cloudflare edge, pecahan fasa DNS/TLS/sambungan, dan baki hari sijil SSL
  - `prometheus` (`localhost:9090`) — pemantauan prestasi scrape Prometheus sendiri
- **Dashboard Grafana Automatik (`Deployment Performance & Infrastructure Monitoring`):** 21 panel tersusun dalam 5 baris *Golden Signals* (Kesihatan & Kependaman, Pecahan Fasa HTTP, Komputasi & Ketepuan, Trafik Rangkaian, dan I/O Storan & Kesihatan Scrape).

### 5. Domain, Akses Selamat & CI/CD (15% + 10% + Bonus)
- **Subdomain Web:** Rekod `A` Cloudflare (proxied) `web.illyashakim.my` → `18.140.151.229` dengan *Configuration Rule* SSL mode `Flexible` khusus untuk subdomain ini.
- **Subdomain Pemantauan:** Cloudflare Tunnel (`devops-monitoring-illyashakim`) menghalakan `monitoring.illyashakim.my` → `http://grafana:3000` tanpa sebarang port masuk pada `monitoring-server`.
- **Workflow GitHub Actions:**
  - `.github/workflows/pages.yml` — Menerbitkan `README.md` (English) dan `README.ms.md` (Bahasa Melayu) secara automatik ke GitHub Pages pada domain tersuai `https://docs.illyashakim.my` (+2% bonus).
  - `.github/workflows/ci.yml` — Menyemak `terraform fmt -check`, `terraform validate`, ujian pra-penerbangan `app`, serta sintaks JSON/YAML Ansible secara automatik pada setiap PR dan *push* (+2% bonus).

---

## Struktur Repositori

```text
final-project/
├── .github/
│   └── workflows/
│       ├── ci.yml                     # Semakan format, validasi, preflight & sintaks
│       └── pages.yml                  # Terbitan automatik dokumentasi dwibahasa ke GitHub Pages
├── app/
│   ├── Dockerfile                     # Multi-stage Node 22 -> Nginx 1.27 Alpine
│   ├── .dockerignore
│   ├── ship.config.json               # Konfigurasi kapal angkasa
│   └── src/                           # Kod sumber aplikasi web Infratify/ship
├── terraform/
│   ├── providers.tf                   # AWS ~> 6.0, remote state S3 dengan use_lockfile
│   ├── variables.tf                   # Pemboleh ubah IP, CIDR, ECR, parameter SSM
│   ├── network.tf                     # VPC 10.0.0.0/24, subnet /25 awam & peribadi, IGW, NAT
│   ├── security.tf                    # SG tanpa port 22 (port 80 awam, 9100 dari 10.0.0.136/32)
│   ├── iam.tf                         # 3 IAM role least-privilege & instance profile
│   ├── ssm_bucket.tf                  # Bucket S3 tersulit untuk pemindahan fail Ansible SSM
│   ├── ec2.tf                         # Pelayan Web, Monitoring, dan Controller ber-bootstrap automatik
│   ├── userdata-controller.sh.tftpl   # Templat bootstrap Ansible Controller
│   ├── inventory.tf                   # Menjana ../ansible/inventory.ini
│   └── outputs.tf                     # IP, bucket SSM, dan arahan aws ssm start-session
├── ansible/
│   ├── ansible.cfg                    # Konfigurasi Ansible untuk sambungan SSM
│   ├── requirements.yml               # Koleksi Galaxy & role geerlingguy.docker
│   ├── site.yml                       # Playbook utama idempoten
│   ├── group_vars/all.yml             # Pemboleh ubah berpusat ECR & pemantauan
│   ├── templates/
│   │   ├── compose.yaml.j2            # Stack Prometheus, Blackbox, Grafana, cloudflared
│   │   ├── prometheus.yml.j2          # Sasaran scrape dinamik
│   │   ├── blackbox.yml.j2            # Modul probe HTTP 2xx
│   │   └── grafana-datasource.yml.j2  # Sumber data Prometheus automatik
│   └── files/
│       ├── grafana-dashboard-provider.yml
│       └── web-server-dashboard.json  # Dashboard 21 panel Golden Signals
├── README.md                          # Dokumentasi (Simple English)
└── README.ms.md                       # Dokumentasi (Bahasa Melayu)
```

---

## Panduan Langkah demi Langkah

### Prasyarat
- AWS CLI dikonfigurasi untuk `ap-southeast-1` bersama bucket state S3 `devops-bootcamp-terraform-illyashakim` dan repositori ECR `devops-bootcamp/final-project-illyashakim`.
- Terraform `>= 1.15`, Docker, serta kunci awam SSH di `~/.ssh/id_ed25519.pub`.
- Token Cloudflare Tunnel disimpan sebagai parameter `SecureString` dalam AWS SSM Parameter Store di `/devops-final-project/cloudflare-tunnel-token`.

### Langkah 1 — Bina Infrastruktur AWS dengan Terraform
```bash
cd terraform
terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
```
Sahkan tiada perbezaan (*zero drift*):
```bash
terraform plan -detailed-exitcode
# Kod keluar 0: No changes. Your infrastructure matches the configuration.
```

### Langkah 2 — Bina & Tolak Imej Multi-Stage ke ECR
```bash
cd app
ECR_URI=262325793885.dkr.ecr.ap-southeast-1.amazonaws.com/devops-bootcamp/final-project-illyashakim

docker build --platform linux/amd64 -t "$ECR_URI:latest" -t "$ECR_URI:ship-v1" .
aws ecr get-login-password --region ap-southeast-1 \
  | docker login --username AWS --password-stdin 262325793885.dkr.ecr.ap-southeast-1.amazonaws.com
docker push "$ECR_URI:latest"
docker push "$ECR_URI:ship-v1"
```

### Langkah 3 — Jalankan Playbook dari Ansible Controller (Melalui SSM)
Sambung ke `ansible-controller` menggunakan arahan SSM daripada `terraform output ssm_commands`:
```bash
aws ssm start-session --target <id-instance-ansible-controller>
sudo su - ubuntu
cd ~/ansible

# Sahkan sambungan ke kedua-dua pelayan sasaran melalui AWS SSM (tanpa port 22)
ansible targets -m ping

# Jalankan playbook utama
ansible-playbook site.yml

# Jalankan semula untuk sahkan idempotency (dijangka: changed=0, failed=0)
ansible-playbook site.yml
```

### Langkah 4 — Sahkan Perkhidmatan Aktif
```bash
# Aplikasi Web awam melalui Cloudflare HTTPS
curl -I https://web.illyashakim.my

# Kesihatan Grafana melalui Cloudflare Tunnel
curl -s https://monitoring.illyashakim.my/api/health
```

### Langkah 5 — Pembersihan Kos (FinOps)
```bash
cd terraform
terraform destroy
```

---

## Bukti Pengesahan

### 1. Ping Ansible SSM & Ujian Idempotency (Larian Kedua)
```text
monitoring-server | SUCCESS => {"changed": false, "ping": "pong"}
web-server        | SUCCESS => {"changed": false, "ping": "pong"}

PLAY RECAP *********************************************************************
monitoring-server : ok=25   changed=0    unreachable=0    failed=0    skipped=12
web-server        : ok=50   changed=0    unreachable=0    failed=0    skipped=27
```

### 2. Sasaran Aktif Prometheus & Metrik Semasa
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
  SSL cert days left       -> 41.29 hari
  CPU busy %               -> 0.64 %
  Memory used %            -> 44.64 %
  Disk used %              -> 45.93 %
```

### 3. Pautan Aktif
- `https://web.illyashakim.my` → `HTTP/2 200` (`server: cloudflare`, aplikasi Three.js `Ship — Launchpad`)
- `https://monitoring.illyashakim.my/api/health` → `{"database": "ok", "version": "13.4.0"}`
