variable "grafana_url" {
  description = "Grafana base URL."
  type        = string
  default     = "http://localhost:3000"
}

variable "grafana_auth" {
  description = "Grafana login as user:password, or a service account token. The default is the local image's built-in login."
  type        = string
  sensitive   = true
  default     = "admin:admin"
}

variable "webhook_url" {
  description = "Where Grafana sends notifications. The default is the receiver in docker-compose.yml."
  type        = string
  default     = "http://webhook:8081/"
}

variable "runbook_base_url" {
  description = "Folder that holds the runbooks."
  type        = string
  default     = "https://github.com/gadhiyap/grafana-slo-alerts-terraform/blob/main/runbooks"
}
