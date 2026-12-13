data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "ansible_ssm_s3_transfer" {
  statement {
    sid    = "ListAnsibleSsmBucket"
    effect = "Allow"
    actions = [
      "s3:ListBucket",
      "s3:GetBucketLocation"
    ]
    resources = [aws_s3_bucket.ansible_ssm.arn]
  }

  statement {
    sid    = "ReadWriteAnsibleSsmObjects"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]
    resources = ["${aws_s3_bucket.ansible_ssm.arn}/*"]
  }
}

# ------------------------------------------------------------------------------
# 1. Web Server IAM Role (SSM + ECR Pull + Ansible SSM S3 Transfer)
# ------------------------------------------------------------------------------
resource "aws_iam_role" "web_server_role" {
  name               = "devops-web-server-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json

  tags = {
    Name    = "devops-web-server-role"
    Role    = "web"
    Project = "devops-final-project"
  }
}

resource "aws_iam_role_policy_attachment" "web_ssm_core" {
  role       = aws_iam_role.web_server_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "web_ecr_pull" {
  name = "devops-web-ecr-pull-policy"
  role = aws_iam_role.web_server_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowEcrAuthToken"
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid    = "AllowEcrPullImage"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage"
        ]
        Resource = var.ecr_repo_arn
      }
    ]
  })
}

resource "aws_iam_role_policy" "web_ansible_ssm_s3" {
  name   = "devops-web-ansible-ssm-s3-policy"
  role   = aws_iam_role.web_server_role.id
  policy = data.aws_iam_policy_document.ansible_ssm_s3_transfer.json
}

resource "aws_iam_instance_profile" "web_server_profile" {
  name = "devops-web-server-profile"
  role = aws_iam_role.web_server_role.name
}

# ------------------------------------------------------------------------------
# 2. Monitoring Server IAM Role (SSM + Ansible SSM S3 Transfer only)
# ------------------------------------------------------------------------------
resource "aws_iam_role" "monitoring_server_role" {
  name               = "devops-monitoring-server-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json

  tags = {
    Name    = "devops-monitoring-server-role"
    Role    = "monitoring"
    Project = "devops-final-project"
  }
}

resource "aws_iam_role_policy_attachment" "monitoring_ssm_core" {
  role       = aws_iam_role.monitoring_server_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "monitoring_ansible_ssm_s3" {
  name   = "devops-monitoring-ansible-ssm-s3-policy"
  role   = aws_iam_role.monitoring_server_role.id
  policy = data.aws_iam_policy_document.ansible_ssm_s3_transfer.json
}

resource "aws_iam_instance_profile" "monitoring_server_profile" {
  name = "devops-monitoring-server-profile"
  role = aws_iam_role.monitoring_server_role.name
}

# ------------------------------------------------------------------------------
# 3. Ansible Controller IAM Role (SSM + Scoped Target Sessions + SSM S3 Transfer)
# ------------------------------------------------------------------------------
resource "aws_iam_role" "ansible_controller_role" {
  name               = "devops-ansible-controller-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json

  tags = {
    Name    = "devops-ansible-controller-role"
    Role    = "controller"
    Project = "devops-final-project"
  }
}

resource "aws_iam_role_policy_attachment" "controller_ssm_core" {
  role       = aws_iam_role.ansible_controller_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "controller_ansible_ssm_s3" {
  name   = "devops-controller-ansible-ssm-s3-policy"
  role   = aws_iam_role.ansible_controller_role.id
  policy = data.aws_iam_policy_document.ansible_ssm_s3_transfer.json
}

resource "aws_iam_role_policy" "controller_ssm_targets" {
  name = "devops-controller-ssm-targets-policy"
  role = aws_iam_role.ansible_controller_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowStartSessionToTargets"
        Effect = "Allow"
        Action = ["ssm:StartSession"]
        Resource = [
          "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:instance/${module.web_server.id}",
          "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:instance/${module.monitoring_server.id}",
          "arn:aws:ssm:${var.aws_region}::document/SSM-SessionManagerRunShell",
          "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:document/SSM-SessionManagerRunShell"
        ]
      },
      {
        Sid    = "AllowManageOwnSessions"
        Effect = "Allow"
        Action = [
          "ssm:TerminateSession",
          "ssm:ResumeSession"
        ]
        Resource = "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:session/*"
      },
      {
        Sid    = "AllowDescribeSsmAndEc2"
        Effect = "Allow"
        Action = [
          "ssm:DescribeSessions",
          "ssm:GetConnectionStatus",
          "ssm:DescribeInstanceInformation",
          "ec2:DescribeInstances"
        ]
        Resource = "*"
      },
      {
        Sid      = "AllowReadCloudflareTunnelTokenParam"
        Effect   = "Allow"
        Action   = ["ssm:GetParameter"]
        Resource = "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter${var.cloudflare_tunnel_token_ssm_param}"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "ansible_controller_profile" {
  name = "devops-ansible-controller-profile"
  role = aws_iam_role.ansible_controller_role.name
}
