variable "aws_region" {
  description = "Rantau AWS untuk infrastruktur projek"
  type        = string
  default     = "ap-southeast-1"
}

variable "az" {
  description = "Availability Zone utama untuk subnet"
  type        = string
  default     = "ap-southeast-1a"
}

variable "ecr_repo_arn" {
  description = "ARN repositori ECR untuk kebenaran pull imej aplikasi web"
  type        = string
  default     = "arn:aws:ecr:ap-southeast-1:262325793885:repository/devops-bootcamp/final-project-illyashakim"
}
