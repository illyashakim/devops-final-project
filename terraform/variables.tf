variable "aws_region" {
  description = "Region AWS untuk infrastruktur projek"
  type        = string
  default     = "ap-southeast-1"
}

variable "az" {
  description = "Availability Zone untuk subnet"
  type        = string
  default     = "ap-southeast-1a"
}

variable "vpc_cidr" {
  description = "CIDR block untuk devops-vpc"
  type        = string
  default     = "10.0.0.0/24"
}

variable "web_private_ip" {
  description = "Private IP untuk web-server"
  type        = string
  default     = "10.0.0.5"
}

variable "controller_private_ip" {
  description = "Private IP untuk ansible-controller"
  type        = string
  default     = "10.0.0.135"
}

variable "monitoring_private_ip" {
  description = "Private IP untuk monitoring-server"
  type        = string
  default     = "10.0.0.136"
}

variable "ecr_repo_arn" {
  description = "ARN repositori ECR untuk imej aplikasi web"
  type        = string
  default     = "arn:aws:ecr:ap-southeast-1:262325793885:repository/devops-bootcamp/final-project-illyashakim"
}

variable "ansible_ssm_bucket_name" {
  description = "Nama S3 bucket sementara untuk pemindahan fail Ansible melalui AWS SSM"
  type        = string
  default     = "devops-bootcamp-ansible-ssm-illyashakim"
}

variable "project_repo_url" {
  description = "URL repositori GitHub projek untuk diselaraskan pada ansible-controller"
  type        = string
  default     = "https://github.com/illyashakim/devops-final-project.git"
}

variable "cloudflare_tunnel_token_ssm_param" {
  description = "Nama parameter SSM SecureString bagi token Cloudflare Tunnel"
  type        = string
  default     = "/devops-final-project/cloudflare-tunnel-token"
}
