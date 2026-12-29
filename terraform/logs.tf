resource "aws_cloudwatch_log_group" "eks_cluster_logs" {
  #checkov:skip=CKV_AWS_338:Cluster logs are retained for 30 days under the environment's log retention policy.
  #checkov:skip=CKV_AWS_158:Uses CloudWatch Logs default encryption; a customer-managed KMS key is not configured.
  name              = "/aws/eks/${local.eks_cluster_name}/cluster"
  retention_in_days = 30
}

resource "aws_cloudwatch_log_group" "eks_container_insights_logs" {
  #checkov:skip=CKV_AWS_338:Container insights logs are retained for 30 days under the environment's log retention policy.
  #checkov:skip=CKV_AWS_158:Uses CloudWatch Logs default encryption; a customer-managed KMS key is not configured.
  for_each = toset(["application", "dataplane", "host", "performance"])

  name              = "/aws/containerinsights/${local.eks_cluster_name}/${each.value}"
  retention_in_days = 30
}
