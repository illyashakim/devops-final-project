# outputs.tf
output "web_public_ip" {
  value = aws_eip.web_eip.public_ip
}

output "web_private_ip" {
  value = module.web_server.private_ip
}

output "ansible_controller_private_ip" {
  value = module.ansible_controller.private_ip
}

output "monitoring_server_private_ip" {
  value = module.monitoring_server.private_ip
}

output "ssm_commands" {
  value = {
    ansible_controller = "aws ssm start-session --target ${module.ansible_controller.id}"
    web_server         = "aws ssm start-session --target ${module.web_server.id}"
    monitoring_server  = "aws ssm start-session --target ${module.monitoring_server.id}"
  }
}
