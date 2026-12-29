output "error_budget" {
  description = "Allowed error ratio, for example 0.001 for a 99.9% target."
  value       = local.error_budget
}

output "error_ratio_query" {
  description = "PromQL for the error ratio, with $window as the range."
  value       = local.error_ratio
}

output "burn_rates" {
  description = "Windows, burn rate and severity of each alert."
  value       = local.burn_rates
}
