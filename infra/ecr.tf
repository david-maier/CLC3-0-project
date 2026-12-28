module "ecr" {
  source  = "terraform-aws-modules/ecr/aws"
  version = "~> 2.0"

  # one registry for backend and frontend
  for_each = toset(["backend", "frontend"])

  repository_name = "${var.aws_resource_project}/${each.key}"

  repository_image_tag_mutability = "MUTABLE"

  # activate vulnerability scanning
  repository_image_scan_on_push = true

  # destroy should remove everything
  repository_force_delete = true

  create_lifecycle_policy = true
  repository_lifecycle_policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Expire all but the 10 most recent images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}

output "ecr_repository_urls" {
  description = "Push targets for CI pipeline"
  value       = { for k, v in module.ecr : k => v.repository_url }
}
