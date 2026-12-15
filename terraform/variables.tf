variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "ansible-automation"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "Existing EC2 key pair name for target instances"
  type        = string
}

variable "my_ip" {
  description = "Your public IPv4 address in CIDR notation, for example 203.0.113.10/32"
  type        = string

  validation {
    condition     = can(cidrhost(var.my_ip, 0)) && can(regex("/32$", var.my_ip))
    error_message = "my_ip must be a single IPv4 address ending in /32."
  }
}