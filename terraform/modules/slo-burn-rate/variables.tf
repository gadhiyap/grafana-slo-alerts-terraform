variable "service" {
  description = "Service name. Used in rule names and as the service label."
  type        = string
}

variable "slo_target" {
  description = "Success target in percent over 30 days, for example 99.9."
  type        = number

  validation {
    condition     = var.slo_target > 0 && var.slo_target < 100
    error_message = "slo_target must be above 0 and below 100. A 100% target leaves no error budget."
  }
}

variable "error_query" {
  description = "PromQL for failed requests per second, as one series with no labels. Use $window for the range."
  type        = string

  validation {
    condition     = strcontains(var.error_query, "[$window]")
    error_message = "error_query must contain [$window]."
  }
}

variable "total_query" {
  description = "PromQL for all requests per second, as one series with no labels. Use $window for the range."
  type        = string

  validation {
    condition     = strcontains(var.total_query, "[$window]")
    error_message = "total_query must contain [$window]."
  }
}

variable "datasource_uid" {
  description = "UID of the Prometheus or Mimir data source."
  type        = string
}

variable "folder_uid" {
  description = "UID of the Grafana folder for the rules."
  type        = string
}

variable "runbook_url" {
  description = "Runbook linked from every alert."
  type        = string
}

variable "labels" {
  description = "Extra labels for every alert."
  type        = map(string)
  default     = {}
}

variable "annotations" {
  description = "Extra annotations for every alert, such as a dashboard link."
  type        = map(string)
  default     = {}
}
