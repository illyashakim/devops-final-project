resource "local_file" "ansible_inventory" {
  filename = "${path.module}/../ansible/inventory.ini"
  content  = <<-EOT
    [web]
    web-server ansible_host=${module.web_server.id} private_ip=${module.web_server.private_ip} public_ip=${aws_eip.web_eip.public_ip}

    [monitoring]
    monitoring-server ansible_host=${module.monitoring_server.id} private_ip=${module.monitoring_server.private_ip}

    [targets:children]
    web
    monitoring

    [targets:vars]
    ansible_connection=amazon.aws.aws_ssm
    ansible_aws_ssm_region=${var.aws_region}
    ansible_aws_ssm_bucket_name=${aws_s3_bucket.ansible_ssm.bucket}
    ansible_aws_ssm_timeout=60
    ansible_python_interpreter=/usr/bin/python3
  EOT
}
