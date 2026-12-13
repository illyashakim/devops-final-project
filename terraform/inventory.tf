resource "local_file" "ansible_inventory" {
  filename = "${path.module}/../ansible/inventory.ini"
  content  = <<-EOT
    [controller]
    ansible-controller ansible_host=${module.ansible_controller.private_ip}

    [web]
    web-server ansible_host=${module.web_server.private_ip} public_ip=${aws_eip.web_eip.public_ip}

    [monitoring]
    monitoring-server ansible_host=${module.monitoring_server.private_ip}

    [targets:children]
    web
    monitoring

    [all:vars]
    ansible_user=ubuntu
    ansible_ssh_private_key_file=~/.ssh/id_ed25519
  EOT
}