terraform {
  required_version = ">= 1.10"

  # The bucket is created by hand, not by Terraform
  backend "s3" {
    bucket       = "clc3-proj-tfstate-977033859524"
    key          = "infra/terraform.tfstate"
    region       = "eu-north-1"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

variable "region" {
  type        = string
  description = "AWS region to deploy resources"
  default     = "eu-north-1"
}

variable "aws_resource_project" {
  type        = string
  description = "Project name for AWS resources"
  default     = "clc3-proj"
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  cluster_name = "${var.aws_resource_project}-eks"
  vpc_cidr     = "10.0.0.0/16"

  # EKS needs >= 2 AZ
  azs = slice(data.aws_availability_zones.available.names, 0, 3)
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.aws_resource_project
      ManagedBy = "terraform"
    }
  }
}

# -- Self signed certificate
resource "tls_private_key" "app" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "tls_self_signed_cert" "app" {
  private_key_pem       = tls_private_key.app.private_key_pem
  validity_period_hours = 8760
  dns_names             = ["demo.internal"]
  allowed_uses          = ["digital_signature", "key_encipherment", "server_auth"]
  subject { common_name = "demo.internal" }
}

resource "aws_acm_certificate" "app" {
  private_key      = tls_private_key.app.private_key_pem
  certificate_body = tls_self_signed_cert.app.cert_pem
  lifecycle { create_before_destroy = true }
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "cluster_name" {
  value = module.aws_eks.cluster_name
}

output "cluster_endpoint" {
  value = module.aws_eks.cluster_endpoint
}

output "kubeconfig_command" {
  description = "Kubectl configuration"
  value       = "aws eks update-kubeconfig --name ${local.cluster_name} --region ${var.region}"
}
