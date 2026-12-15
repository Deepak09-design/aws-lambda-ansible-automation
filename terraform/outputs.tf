output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = [
    aws_subnet.public_1.id,
    aws_subnet.public_2.id
  ]
}

output "controller_instance_id" {
  value = aws_instance.controller.id
}

output "controller_public_ip" {
  value = aws_instance.controller.public_ip
}

output "controller_private_ip" {
  value = aws_instance.controller.private_ip
}

output "target_asg_name" {
  value = aws_autoscaling_group.target.name
}

output "target_security_group_id" {
  value = aws_security_group.target.id
}

output "controller_security_group_id" {
  value = aws_security_group.controller.id
}