# Eid Rush: extra fuchka stalls (EC2) for the Eid crowd, opened and closed by Jenkins.
# Credentials come from the environment (AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY),
# which Jenkins injects from its credential store - never from this repo.

locals {
  emulated = var.aws_endpoint != ""
}

provider "aws" {
  region = var.region

  # Only needed for the emulator; harmless defaults for real AWS
  skip_credentials_validation = local.emulated
  skip_requesting_account_id  = local.emulated
  skip_metadata_api_check     = local.emulated
  s3_use_path_style           = local.emulated

  endpoints {
    ec2      = var.aws_endpoint
    s3       = var.aws_endpoint
    dynamodb = var.aws_endpoint
    sts      = var.aws_endpoint
    iam      = var.aws_endpoint
  }

  default_tags {
    tags = {
      Owner     = var.owner
      Project   = "fuchka-express"
      Event     = "eid-rush"
      ManagedBy = "terraform"
    }
  }
}

data "aws_vpc" "default" {
  default = true
}

resource "aws_security_group" "stall" {
  name        = "eid-rush-stall"
  description = "Eid Rush stalls: web for customers, SSH for admin, Zabbix agent for monitoring"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Customers (HTTP)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Admin SSH (lab network only)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  ingress {
    description = "Zabbix server to agent (passive checks)"
    from_port   = 10050
    to_port     = 10050
    protocol    = "tcp"
    cidr_blocks = ["${var.zabbix_server}/32"]
  }

  egress {
    description = "All outbound (apt, Docker Hub, Zabbix active checks)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "eid-rush-stall-sg"
  }
}

resource "aws_instance" "stall" {
  count = var.stall_count

  ami                    = var.ami_id
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.stall.id]

  # Every stall installs Zabbix Agent 2 and auto-registers (HostMetadata=fuchka-linux, Mission 6)
  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    zabbix_server = var.zabbix_server
    hostname      = "eid-stall-${count.index + 1}"
  })

  tags = {
    Name = "eid-stall-${count.index + 1}"
  }
}
