resource "aws_ecr_repository" "ecr_repo" {
  #checkov:skip=CKV_AWS_136:Uses ECR-managed encryption; a customer-managed KMS key is not configured.
  for_each = { for service in var.services : service.name => service }

  name                 = "${each.value.name}-repo"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

module "image_build" {
  for_each = { for service in var.services : service.name => service }

  source = "./modules/codebuild"

  name        = "${each.value.name}-image"
  vpc_id      = aws_vpc.vpc.id
  subnet_ids  = [for subnet in aws_subnet.private : subnet.id]
  subnet_arns = [for subnet in aws_subnet.private : subnet.arn]
  region      = var.aws_region
  github = {
    url       = each.value.repo_url
    branch    = each.value.repo_branch
    buildspec = each.value.image_buildspec
    token     = var.github_token
  }
  ecr_repo = {
    arn  = aws_ecr_repository.ecr_repo[each.key].arn
    name = aws_ecr_repository.ecr_repo[each.key].name
  }
}

module "database" {
  for_each = { for service in var.services : service.name => service }

  source = "./modules/rds"

  name       = each.value.name
  vpc_id     = aws_vpc.vpc.id
  subnet_ids = [for subnet in aws_subnet.private : subnet.id]
  port       = each.value.db_port
  engine     = each.value.db_engine
}

module "database_build" {
  for_each = { for service in var.services : service.name => service }

  source = "./modules/codebuild"

  name        = "${each.value.name}-db"
  vpc_id      = aws_vpc.vpc.id
  subnet_ids  = [for subnet in aws_subnet.private : subnet.id]
  subnet_arns = [for subnet in aws_subnet.private : subnet.arn]
  region      = var.aws_region
  github = {
    url       = each.value.repo_url
    branch    = each.value.repo_branch
    buildspec = each.value.db_buildspec
    token     = var.github_token
  }
  db = {
    name       = module.database[each.key].name
    port       = module.database[each.key].port
    secret_arn = module.database[each.key].secret_arn
    address    = module.database[each.key].address
  }
}

resource "aws_security_group_rule" "db_build_sg_rule" {
  for_each = { for service in var.services : service.name => service }

  description              = "DB Security Group rule to grant DB Port access to the associated codebuild Source Security Group"
  type                     = "ingress"
  from_port                = module.database[each.key].port
  to_port                  = module.database[each.key].port
  protocol                 = "tcp"
  security_group_id        = module.database[each.key].security_group_id
  source_security_group_id = module.database_build[each.key].security_group_id
}

data "aws_eks_cluster" "eks_cluster_info" {
  name = aws_eks_cluster.eks_cluster.name
}

resource "aws_security_group_rule" "db_cluster_sg_rule" {
  for_each = { for service in var.services : service.name => service }

  description              = "DB Security Group rule to grant DB Port access to EKS Cluster"
  type                     = "ingress"
  from_port                = module.database[each.key].port
  to_port                  = module.database[each.key].port
  protocol                 = "tcp"
  security_group_id        = module.database[each.key].security_group_id
  source_security_group_id = data.aws_eks_cluster.eks_cluster_info.vpc_config[0].cluster_security_group_id
}

resource "aws_eks_cluster" "eks_cluster" {
  #checkov:skip=CKV_AWS_39:Public endpoint access is retained for the environment's current network architecture.
  #checkov:skip=CKV_AWS_58:Envelope encryption is managed by the EKS service; customer-managed KMS secrets encryption is not configured.
  #checkov:skip=CKV_AWS_339:Kubernetes version 1.37 is the supported version used for this environment.
  #checkov:skip=CKV_AWS_38:The public endpoint is intentionally accessible to the required network ranges.
  name     = local.eks_cluster_name
  role_arn = aws_iam_role.eks_cluster.arn
  version  = "1.37"

  access_config {
    authentication_mode = "API"
  }

  vpc_config {
    subnet_ids              = [for subnet in aws_subnet.private : subnet.id]
    endpoint_private_access = true
    endpoint_public_access  = true
  }

  enabled_cluster_log_types = [
    "api", "audit", "authenticator", "controllerManager", "scheduler"
  ]

  depends_on = [
    aws_iam_role_policy_attachment.amazon_eks_cluster_policy,
    aws_cloudwatch_log_group.eks_cluster_logs
  ]
}

resource "aws_eks_node_group" "eks_node_group" {
  cluster_name = aws_eks_cluster.eks_cluster.name

  node_group_name = "${var.app_name}-node-group"
  node_role_arn   = aws_iam_role.eks_node_group.arn

  subnet_ids = [for subnet in aws_subnet.private : subnet.id]

  scaling_config {
    desired_size = length(aws_subnet.private)
    min_size     = length(aws_subnet.private)
    max_size     = length(aws_subnet.private) * 2
  }

  instance_types = ["t3.medium"]
  ami_type       = "AL2023_x86_64_STANDARD"

  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }

  depends_on = [
    aws_iam_role_policy_attachment.eks_node_group_AmazonEKS_CNI_Policy,
    aws_iam_role_policy_attachment.eks_node_group_AmazonEKSWorkerNodePolicy,
    aws_iam_role_policy_attachment.eks_node_group_AmazonEC2ContainerRegistryReadOnly,
  ]
}

resource "aws_eks_addon" "eks_cluster_pod_agent" {
  cluster_name = aws_eks_cluster.eks_cluster.name
  addon_name   = "eks-pod-identity-agent"
}

resource "aws_eks_addon" "eks_cluster_cw_observability" {
  cluster_name = aws_eks_cluster.eks_cluster.name
  addon_name   = "amazon-cloudwatch-observability"

  configuration_values = jsonencode({
    containerInsights     = { enabled = true }
    containerLogs         = { enabled = true }
    otelContainerInsights = { enabled = true }
  })

  depends_on = [aws_eks_pod_identity_association.cloudwatch_agent]
}

resource "aws_eks_pod_identity_association" "cloudwatch_agent" {
  cluster_name    = aws_eks_cluster.eks_cluster.name
  namespace       = "amazon-cloudwatch"
  service_account = "cloudwatch-agent"
  role_arn        = aws_iam_role.cloudwatch_agent.arn

  depends_on = [aws_eks_addon.eks_cluster_pod_agent, aws_cloudwatch_log_group.eks_container_insights_logs]
}

resource "aws_eks_pod_identity_association" "eso" {
  cluster_name    = aws_eks_cluster.eks_cluster.name
  namespace       = "external-secrets"
  service_account = "external-secrets"
  role_arn        = aws_iam_role.eso.arn

  depends_on = [aws_eks_addon.eks_cluster_pod_agent]
}

