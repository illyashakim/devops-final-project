data "aws_ami" "ubuntu_2404" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd*/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_key_pair" "bootcamp_key" {
  key_name   = "devops-final-key"
  public_key = file("~/.ssh/id_ed25519.pub")
}

module "web_server" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.0"

  name                   = "web-server"
  ami                    = data.aws_ami.ubuntu_2404.id
  instance_type          = "t3.micro"
  key_name               = aws_key_pair.bootcamp_key.key_name
  subnet_id              = module.devops_vpc.public_subnets[0]
  private_ip             = var.web_private_ip
  iam_instance_profile   = aws_iam_instance_profile.web_server_profile.name
  create_security_group  = false
  vpc_security_group_ids = [module.public_sg.id]

  tags = {
    Name    = "web-server"
    Role    = "web"
    Project = "devops-final-project"
  }
}

resource "aws_eip" "web_eip" {
  instance = module.web_server.id
  domain   = "vpc"

  tags = {
    Name    = "web-server-eip"
    Project = "devops-final-project"
  }
}

module "monitoring_server" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.0"

  name                   = "monitoring-server"
  ami                    = data.aws_ami.ubuntu_2404.id
  instance_type          = "t3.micro"
  key_name               = aws_key_pair.bootcamp_key.key_name
  subnet_id              = module.devops_vpc.private_subnets[0]
  private_ip             = var.monitoring_private_ip
  iam_instance_profile   = aws_iam_instance_profile.monitoring_server_profile.name
  create_security_group  = false
  vpc_security_group_ids = [module.private_sg.id]

  tags = {
    Name    = "monitoring-server"
    Role    = "monitoring"
    Project = "devops-final-project"
  }
}

module "ansible_controller" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.0"

  name                        = "ansible-controller"
  ami                         = data.aws_ami.ubuntu_2404.id
  instance_type               = "t3.micro"
  key_name                    = aws_key_pair.bootcamp_key.key_name
  subnet_id                   = module.devops_vpc.private_subnets[0]
  private_ip                  = var.controller_private_ip
  iam_instance_profile        = aws_iam_instance_profile.ansible_controller_profile.name
  create_security_group       = false
  vpc_security_group_ids      = [module.private_sg.id]
  user_data_replace_on_change = true

  user_data = templatefile("${path.module}/userdata-controller.sh.tftpl", {
    web_instance_id        = module.web_server.id
    web_private_ip         = module.web_server.private_ip
    web_public_ip          = aws_eip.web_eip.public_ip
    monitoring_instance_id = module.monitoring_server.id
    monitoring_private_ip  = module.monitoring_server.private_ip
    aws_region             = var.aws_region
    ssm_bucket_name        = aws_s3_bucket.ansible_ssm.bucket
    project_repo_url       = var.project_repo_url
  })

  tags = {
    Name    = "ansible-controller"
    Role    = "controller"
    Project = "devops-final-project"
  }
}
