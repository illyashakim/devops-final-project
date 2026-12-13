output "web_public_ip" {
  description = "Elastic IP awam untuk web-server"
  value       = aws_eip.web_eip.public_ip
}

output "web_private_ip" {
  description = "Private IP untuk web-server"
  value       = module.web_server.private_ip
}

output "ansible_controller_private_ip" {
  description = "Private IP untuk ansible-controller"
  value       = module.ansible_controller.private_ip
}

output "monitoring_server_private_ip" {
  description = "Private IP untuk monitoring-server"
  value       = module.monitoring_server.private_ip
}

output "ansible_ssm_bucket" {
  description = "S3 bucket sementara untuk sambungan Ansible melalui AWS SSM"
  value       = aws_s3_bucket.ansible_ssm.bucket
}

output "ssm_commands" {
  description = "Arahan AWS SSM untuk akses setiap pelayan"
  value = {
    ansible_controller = "aws ssm start-session --target ${module.ansible_controller.id}"
    web_server         = "aws ssm start-session --target ${module.web_server.id}"
    monitoring_server  = "aws ssm start-session --target ${module.monitoring_server.id}"
  }
}
