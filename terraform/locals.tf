locals {
  eks_cluster_name = "${var.app_name}-cluster"
    service_account = "${var.app_name}-helm-role"
}
