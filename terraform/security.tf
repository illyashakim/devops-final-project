module "public_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "~> 6.0"

  name            = "devops-public-sg"
  use_name_prefix = true
  vpc_id          = module.devops_vpc.vpc_id

  ingress_rules = {
    http = {
      cidr_ipv4   = "0.0.0.0/0"
      ip_protocol = "tcp"
      from_port   = 80
      to_port     = 80
      description = "Akses HTTP ke Web Server"
    }
    node_exporter_monitoring = {
      cidr_ipv4   = "${var.monitoring_private_ip}/32"
      ip_protocol = "tcp"
      from_port   = 9100
      to_port     = 9100
      description = "Scrape Node Exporter dari Monitoring Server sahaja (10.0.0.136/32)"
    }
  }

  egress_rules = {
    all = {
      cidr_ipv4   = "0.0.0.0/0"
      ip_protocol = "-1"
      description = "Benarkan semua trafik keluar (SSM, ECR, apt, Docker)"
    }
  }

  tags = {
    Name    = "devops-public-sg"
    Project = "devops-final-project"
  }
}

module "private_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "~> 6.0"

  name            = "devops-private-sg"
  use_name_prefix = true
  vpc_id          = module.devops_vpc.vpc_id

  # Tiada port masuk dibuka: Ansible guna AWS SSM (tanpa port 22)
  # dan Grafana didedahkan secara keluar melalui Cloudflare Tunnel.
  ingress_rules = {}

  egress_rules = {
    all = {
      cidr_ipv4   = "0.0.0.0/0"
      ip_protocol = "-1"
      description = "Benarkan trafik keluar melalui NAT Gateway (SSM, S3, Cloudflare Tunnel, scrape 9100)"
    }
  }

  tags = {
    Name    = "devops-private-sg"
    Project = "devops-final-project"
  }
}
