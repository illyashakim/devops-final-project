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
    https = {
      cidr_ipv4   = "0.0.0.0/0"
      ip_protocol = "tcp"
      from_port   = 443
      to_port     = 443
      description = "Akses HTTPS ke Web Server"
    }
    ssh_vpc = {
      cidr_ipv4   = var.vpc_cidr
      ip_protocol = "tcp"
      from_port   = 22
      to_port     = 22
      description = "SSH dari dalam VPC"
    }
    node_exporter_vpc = {
      cidr_ipv4   = var.vpc_cidr
      ip_protocol = "tcp"
      from_port   = 9100
      to_port     = 9100
      description = "Scrape Node Exporter dalam VPC"
    }
  }

  egress_rules = {
    all = {
      cidr_ipv4   = "0.0.0.0/0"
      ip_protocol = "-1"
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

  ingress_rules = {
    ssh_vpc = {
      cidr_ipv4   = var.vpc_cidr
      ip_protocol = "tcp"
      from_port   = 22
      to_port     = 22
      description = "SSH dari dalam VPC"
    }
    node_exporter_vpc = {
      cidr_ipv4   = var.vpc_cidr
      ip_protocol = "tcp"
      from_port   = 9100
      to_port     = 9100
      description = "Node Exporter dalam VPC"
    }
    prometheus_vpc = {
      cidr_ipv4   = var.vpc_cidr
      ip_protocol = "tcp"
      from_port   = 9090
      to_port     = 9090
      description = "Prometheus dalam VPC"
    }
    grafana_vpc = {
      cidr_ipv4   = var.vpc_cidr
      ip_protocol = "tcp"
      from_port   = 3000
      to_port     = 3000
      description = "Grafana dalam VPC"
    }
  }

  egress_rules = {
    all = {
      cidr_ipv4   = "0.0.0.0/0"
      ip_protocol = "-1"
    }
  }

  tags = {
    Name    = "devops-private-sg"
    Project = "devops-final-project"
  }
}