output "stall_ids" {
  description = "EC2 instance IDs of the Eid stalls"
  value       = aws_instance.stall[*].id
}

output "stall_private_ips" {
  description = "Private IPs of the Eid stalls"
  value       = aws_instance.stall[*].private_ip
}

output "security_group_id" {
  description = "Security group shared by all stalls"
  value       = aws_security_group.stall.id
}

output "owner" {
  description = "Owner tag on every resource"
  value       = var.owner
}
