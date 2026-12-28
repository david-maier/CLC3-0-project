module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "${var.aws_resource_project}-vpc"
  cidr = local.vpc_cidr
  azs  = local.azs

  # 10.0.1.0/24, 10.0.2.0/24, 10.0.3.0/24 - NAT gateway and public LBs.
  public_subnets = [for i, az in local.azs : cidrsubnet(local.vpc_cidr, 8, i + 1)]
  # 10.0.11.0/24, 10.0.12.0/24, 10.0.13.0/24 - the EKS worker nodes.
  private_subnets = [for i, az in local.azs : cidrsubnet(local.vpc_cidr, 8, i + 11)]

  # One NAT for all AZs.
  enable_nat_gateway = true
  single_nat_gateway = true

  enable_dns_hostnames = true
  enable_dns_support   = true

  public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
}
