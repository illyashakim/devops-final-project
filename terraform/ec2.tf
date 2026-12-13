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
  private_ip             = "10.0.0.5"
  iam_instance_profile   = aws_iam_instance_profile.devops_ec2_profile.name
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

module "ansible_controller" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.0"

  name                   = "ansible-controller"
  ami                    = data.aws_ami.ubuntu_2404.id
  instance_type          = "t3.micro"
  key_name               = aws_key_pair.bootcamp_key.key_name
  subnet_id              = module.devops_vpc.private_subnets[0]
  private_ip             = "10.0.0.135"
  iam_instance_profile   = aws_iam_instance_profile.devops_ec2_profile.name
  create_security_group  = false
  vpc_security_group_ids = [module.private_sg.id]

  tags = {
    Name    = "ansible-controller"
    Role    = "controller"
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
  private_ip             = "10.0.0.136"
  iam_instance_profile   = aws_iam_instance_profile.devops_ec2_profile.name
  create_security_group  = false
  vpc_security_group_ids = [module.private_sg.id]

  tags = {
    Name    = "monitoring-server"
    Role    = "monitoring"
    Project = "devops-final-project"
  }
}