variable "region" {
  description = "AWS region (Mumbai is the closest to Dhaka)"
  type        = string
  default     = "ap-south-1"
}

variable "aws_endpoint" {
  description = "AWS API endpoint. The emulator on the shop VM; set to \"\" for real AWS"
  type        = string
  default     = "http://192.168.56.10:4566"
}

variable "owner" {
  description = "Owner tag on every resource"
  type        = string
  default     = "jubayerdevops"
}

variable "stall_count" {
  description = "How many extra Eid Rush servers to open"
  type        = number
  default     = 2

  validation {
    condition     = var.stall_count >= 1 && var.stall_count <= 5
    error_message = "Open between 1 and 5 Eid stalls."
  }
}

variable "instance_type" {
  description = "EC2 size for each stall"
  type        = string
  default     = "t3.micro"
}

variable "ami_id" {
  description = "Ubuntu 24.04 LTS AMI (ap-south-1)"
  type        = string
  default     = "ami-0f58b397bc5c1f2e8"
}

variable "admin_cidr" {
  description = "Only this network may SSH into the stalls"
  type        = string
  default     = "192.168.56.0/24"
}

variable "zabbix_server" {
  description = "Zabbix server the stalls report to (Mission 6)"
  type        = string
  default     = "192.168.56.10"
}
