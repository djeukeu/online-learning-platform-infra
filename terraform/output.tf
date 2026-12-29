output "eks_cluster" {
  value = {
    name     = aws_eks_cluster.eks_cluster.id
    endpoint = aws_eks_cluster.eks_cluster.endpoint
  }
}

output "observability_alert_topic_arn" {
  value = aws_sns_topic.observability_alerts.arn
}

output "db_secret_arns" {
  value = {
    for service, database in module.database :
    service => database.secret_arn
  }
}

output "db_addresses" {
  value = {
    for service, database in module.database :
    service => database.address
  }
}

output "db_ports" {
  value = {
    for service, database in module.database :
    service => database.port
  }
}

output "db_names" {
  value = {
    for service, database in module.database :
    service => database.name
  }
}