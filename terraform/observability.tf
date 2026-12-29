resource "aws_sns_topic" "observability_alerts" {
  #checkov:skip=CKV_AWS_26:SNS observability notifications use AWS-managed encryption; a customer-managed KMS key is not configured.
  name = "${var.app_name}-observability-alerts"
}

resource "aws_sns_topic_subscription" "observability_alert_email" {
  count = var.alert_email == null ? 0 : 1

  topic_arn = aws_sns_topic.observability_alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_metric_alarm" "eks_node_cpu_utilization" {
  alarm_name          = "${var.app_name}-eks-node-cpu-utilization"
  alarm_description   = "Average EKS node CPU utilization is above 80%."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = 80
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.observability_alerts.arn]

  metric_query {
    id          = "node_cpu"
    expression  = "SELECT AVG(node_cpu_utilization) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'"
    period      = 60
    return_data = true
  }
}

resource "aws_cloudwatch_metric_alarm" "eks_node_memory_utilization" {
  alarm_name          = "${var.app_name}-eks-node-memory-utilization"
  alarm_description   = "Average EKS node memory utilization is above 80%."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = 80
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.observability_alerts.arn]

  metric_query {
    id          = "node_memory"
    expression  = "SELECT AVG(node_memory_utilization) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'"
    period      = 60
    return_data = true
  }
}

resource "aws_cloudwatch_metric_alarm" "eks_pod_cpu_utilization" {
  alarm_name          = "${var.app_name}-eks-pod-cpu-utilization"
  alarm_description   = "Average EKS pod CPU utilization is above 80%."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = 80
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.observability_alerts.arn]

  metric_query {
    id          = "pod_cpu"
    expression  = "SELECT AVG(pod_cpu_utilization) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'"
    period      = 60
    return_data = true
  }
}

resource "aws_cloudwatch_metric_alarm" "eks_pod_memory_utilization" {
  alarm_name          = "${var.app_name}-eks-pod-memory-utilization"
  alarm_description   = "Average EKS pod memory utilization is above 80%."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = 80
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.observability_alerts.arn]

  metric_query {
    id          = "pod_memory"
    expression  = "SELECT AVG(pod_memory_utilization) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'"
    period      = 60
    return_data = true
  }
}

resource "aws_cloudwatch_metric_alarm" "eks_failed_nodes" {
  alarm_name          = "${var.app_name}-eks-failed-nodes"
  alarm_description   = "One or more EKS worker nodes are unhealthy."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  threshold           = 1
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.observability_alerts.arn]

  metric_query {
    id          = "failed_nodes"
    expression  = "SELECT MAX(cluster_failed_node_count) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'"
    period      = 60
    return_data = true
  }
}

resource "aws_cloudwatch_metric_alarm" "service_availability" {
  for_each = toset(var.services[*].name)

  alarm_name          = "${var.app_name}-${each.value}-service-availability"
  alarm_description   = "The service has fewer than its two expected running pods; this can indicate an unavailable service or failed rollout."
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = 2
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.observability_alerts.arn]

  metric_query {
    id          = "running_pods"
    expression  = "SELECT SUM(service_number_of_running_pods) FROM SCHEMA(\"ContainerInsights\", ClusterName, Namespace, Service) WHERE ClusterName = '${local.eks_cluster_name}' AND Namespace = 'default' AND Service = '${each.value}'"
    period      = 60
    return_data = true
  }
}

resource "aws_cloudwatch_dashboard" "observability" {
  dashboard_name = "${var.app_name}-observability"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          title  = "EKS CPU and memory utilization (%)"
          view   = "timeSeries"
          region = var.aws_region
          period = 60
          metrics = [
            [{ expression = "SELECT AVG(node_cpu_utilization) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'", id = "node_cpu", label = "Node CPU" }],
            [{ expression = "SELECT AVG(node_memory_utilization) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'", id = "node_memory", label = "Node memory" }],
            [{ expression = "SELECT AVG(pod_cpu_utilization) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'", id = "pod_cpu", label = "Pod CPU" }],
            [{ expression = "SELECT AVG(pod_memory_utilization) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'", id = "pod_memory", label = "Pod memory" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          title  = "API throughput, target error rate, and response time"
          view   = "timeSeries"
          region = var.aws_region
          period = 60
          metrics = [
            [{ expression = "SEARCH('{AWS/ApplicationELB,LoadBalancer} MetricName=\"RequestCount\" gateway-service', 'Sum', 60)", id = "request_counts", visible = false }],
            [{ expression = "SEARCH('{AWS/ApplicationELB,LoadBalancer} MetricName=\"HTTPCode_Target_5XX_Count\" gateway-service', 'Sum', 60)", id = "target_errors", visible = false }],
            [{ expression = "SEARCH('{AWS/ApplicationELB,LoadBalancer} MetricName=\"TargetResponseTime\" gateway-service', 'Average', 60)", id = "target_response_times", visible = false }],
            [{ expression = "SUM(request_counts)", id = "throughput", label = "Requests per minute" }],
            [{ expression = "100 * SUM(target_errors) / SUM(request_counts)", id = "error_rate", label = "Target 5xx rate (%)" }],
            [{ expression = "AVG(target_response_times)", id = "response_time", label = "Target response time (seconds)" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          title  = "EKS pod restarts and service availability"
          view   = "timeSeries"
          region = var.aws_region
          period = 60
          metrics = [
            [{ expression = "SELECT SUM(pod_number_of_container_restarts) FROM SCHEMA(\"ContainerInsights\", ClusterName, Namespace, PodName) WHERE ClusterName = '${local.eks_cluster_name}'", id = "pod_restarts", label = "Container restarts" }],
            [{ expression = "SELECT SUM(service_number_of_running_pods) FROM SCHEMA(\"ContainerInsights\", ClusterName, Namespace, Service) WHERE ClusterName = '${local.eks_cluster_name}' AND Namespace = 'default' AND Service = 'auth-service'", id = "auth_pods", label = "Auth running pods" }],
            [{ expression = "SELECT SUM(service_number_of_running_pods) FROM SCHEMA(\"ContainerInsights\", ClusterName, Namespace, Service) WHERE ClusterName = '${local.eks_cluster_name}' AND Namespace = 'default' AND Service = 'course-service'", id = "course_pods", label = "Course running pods" }],
            [{ expression = "SELECT SUM(service_number_of_running_pods) FROM SCHEMA(\"ContainerInsights\", ClusterName, Namespace, Service) WHERE ClusterName = '${local.eks_cluster_name}' AND Namespace = 'default' AND Service = 'payment-service'", id = "payment_pods", label = "Payment running pods" }]
          ]
        }
      },
      {
        type   = "log"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          title         = "Application error logs"
          view          = "table"
          region        = var.aws_region
          logGroupNames = [aws_cloudwatch_log_group.eks_container_insights_logs["application"].name]
          query         = "fields @timestamp, @logStream, @message | filter @message like /(?i)(error|exception|fatal)/ | sort @timestamp desc | limit 50"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 12
        width  = 12
        height = 6
        properties = {
          title  = "Kubernetes node capacity"
          view   = "singleValue"
          region = var.aws_region
          period = 60
          metrics = [
            [{ expression = "SELECT MAX(cluster_node_count) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'", id = "node_count", label = "Worker nodes" }],
            [{ expression = "SELECT MAX(node_cpu_limit) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'", id = "node_cpu_capacity", label = "Node CPU capacity" }],
            [{ expression = "SELECT MAX(node_memory_limit) FROM SCHEMA(\"ContainerInsights\", ClusterName) WHERE ClusterName = '${local.eks_cluster_name}'", id = "node_memory_capacity", label = "Node memory capacity" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 12
        width  = 12
        height = 6
        properties = {
          title  = "HPA current and desired replicas"
          view   = "timeSeries"
          region = var.aws_region
          period = 60
          metrics = [
            [{ expression = "SEARCH('{ContainerInsights/Prometheus} MetricName=\"kube_horizontalpodautoscaler_status_current_replicas\" ClusterName=\"${local.eks_cluster_name}\"', 'Maximum', 60)", id = "hpa_current", label = "Current replicas" }],
            [{ expression = "SEARCH('{ContainerInsights/Prometheus} MetricName=\"kube_horizontalpodautoscaler_status_desired_replicas\" ClusterName=\"${local.eks_cluster_name}\"', 'Maximum', 60)", id = "hpa_desired", label = "Desired replicas" }]
          ]
        }
      }
    ]
  })
}
