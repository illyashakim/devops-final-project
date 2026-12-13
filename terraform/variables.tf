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

variable "iam_role_name" {
  description = "Nama IAM Role dan Instance Profile untuk EC2"
  type        = string
  default     = "devops-ec2-ssm-role"
}

variable "ecr_repo_arn" {
  description = "ARN repositori ECR untuk imej aplikasi web"
  type        = string
  default     = "arn:aws:ecr:ap-southeast-1:262325793885:repository/devops-bootcamp/final-project-illyashakim"
}