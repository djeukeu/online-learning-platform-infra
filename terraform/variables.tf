variable "app_name" {
  type = string
}

variable "aws_region" {
  default = "us-east-1"
  type    = string
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "Wrong environment value!"
  }
}

variable "services" {
  type = list(object({
    name            = string
    db_port         = number
    db_engine       = string
    repo_url        = string
    repo_branch     = string
    db_buildspec    = string
    image_buildspec = string
  }))
}

variable "github_token" {
  type = string
}

variable "alert_email" {
  description = "Optional email address for CloudWatch alarm notifications. The subscription must be confirmed."
  type        = string
  default     = null
  nullable    = true
}

variable "eks_admin_role_arn" {
  description = "IAM role ARN to grant cluster administrator access."
  type        = string

  validation {
    condition     = can(regex("^arn:[^:]+:iam::[0-9]{12}:role/.+$", var.eks_admin_role_arn))
    error_message = "eks_admin_role_arn must be an IAM role ARN, not an STS assumed-role ARN."
  }
}


