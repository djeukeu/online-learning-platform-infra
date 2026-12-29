# Automated Cloud-Native Microservice Deployment with Terraform & Kubernetes

This project is a microservice application which uses Terraform to provision cloud resources and Kubernetes for container orchestration.

## 🚀 Project Description

It consists of three main microservices:

* [Auth Service:](https://github.com/djeukeu/online-learning-platform-auth) A user management and authentication service that uses a MySQL database.
* [Course Service:](https://github.com/djeukeu/online-learning-platform-course) Manages courses, lessons, and related data using a PostgreSQL database.
* [Payment Service:](https://github.com/djeukeu/online-learning-platform-payment) Handles payments and transactions using a PostgreSQL database.

The Terraform project provisions AWS EKS and three RDS instances, as well as the supporting networking, IAM and Helm configurations needed to run the microservices.

The Kubernetes project isolates each service with its own deployment and database connection, and provides a clusterIP for internal communication between services. To make the services available externally, the kubernetes project was separated into two environments: development and production. The development environment uses Nginx Ingress to route traffic to the correct services, and the production environment uses AWS ALB for external exposure.

## Monitoring and observability

The EKS CloudWatch Observability add-on collects Container Insights metrics, OTel kube-state metrics, and application container logs. Terraform provisions a CloudWatch dashboard for node and pod CPU/memory utilization, node capacity, pod restarts, HPA current and desired replica counts, service pod availability, ALB request throughput, target 5xx rate and response time, and application error logs. CloudWatch alarms notify on elevated CPU/memory utilization, unhealthy nodes, or any of the three services falling below its two expected running pods. A low running-pod count also helps identify failed or stalled rollouts. HPA replica data appears when HorizontalPodAutoscaler resources are present. OTel metric ingestion is subject to CloudWatch pricing.

Alarms publish to the `observability_alert_topic_arn` SNS topic output. To receive email alerts, set the optional Terraform variable `alert_email`; confirm the subscription from AWS's confirmation email. Without an email subscriber, alerts are still published to the SNS topic but are not delivered to an inbox.

The ALB request/error/latency panels require the production ingress load balancer to have emitted metrics, and match its configured `gateway-service` name. Target 5xx rate and response time reflect traffic at the ALB; route-level metrics require application instrumentation and are not inferred by Terraform.

## 📌 Diagrams

![System Architecture Diagram](https://github.com/djeukeu/online-learning-platform-infra/blob/master/microservice-1.png)

![Application Traffic Flow](https://github.com/djeukeu/online-learning-platform-infra/blob/master/microservice-2.png)