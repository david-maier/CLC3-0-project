resource "random_password" "db" {
  length  = 32
  special = false
}

resource "aws_security_group" "db" {
  name_prefix = "${var.aws_resource_project}-db-"
  description = "PostgreSQL access for the EKS"
  vpc_id      = module.vpc.vpc_id
}

locals {
  db_name = "forum"
}

# sec group to allow inbound and outbound traffic from port 5432
resource "aws_vpc_security_group_ingress_rule" "db_from_cluster" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = module.aws_eks.cluster_primary_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "PostgreSQL from EKS nodes"
}

module "rds" {
  source  = "terraform-aws-modules/rds/aws"
  version = "~> 6.0"

  identifier = "${var.aws_resource_project}-db"

  engine               = "postgres"
  engine_version       = "17.7"
  family               = "postgres17"
  major_engine_version = "17"
  instance_class       = "db.t4g.micro"

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = local.db_name
  username = local.db_name
  password = random_password.db.result

  # script generates the pwd automatically and doesn't use the secret manager
  manage_master_user_password = false

  create_db_subnet_group = true
  subnet_ids             = module.vpc.private_subnets
  vpc_security_group_ids = [aws_security_group.db.id]

  # redundancy not needed
  multi_az = false

  # guarded by private subnet
  publicly_accessible = false

  # no backups and no final snapshot
  backup_retention_period = 0
  skip_final_snapshot     = true
  deletion_protection     = false

  create_monitoring_role = false
  monitoring_interval    = 0
}

output "db_endpoint" {
  description = "host:port of the database"
  value       = module.rds.db_instance_endpoint
}

output "database_url" {
  description = "DATABASE_URL for the backend which should be put in a Kubernetes Secret"
  value       = "postgresql+psycopg://${local.db_name}:${random_password.db.result}@${module.rds.db_instance_endpoint}/${local.db_name}"
  sensitive   = true
}
