resource "grafana_apps_notifications_receiver_v1beta1" "webhook" {
  metadata {
    uid = "slo-webhook"
  }

  spec {
    title = "SLO webhook"

    webhook_v1 {
      uid = "slo-webhook-default"
      url = var.webhook_url
    }
  }
}

# Replaces the whole notification policy tree of the organization.
resource "grafana_notification_policy" "root" {
  contact_point   = grafana_apps_notifications_receiver_v1beta1.webhook.spec.title
  group_by        = ["grafana_folder", "service", "severity"]
  group_wait      = "30s"
  group_interval  = "5m"
  repeat_interval = "4h"

  policy {
    matcher {
      label = "severity"
      match = "="
      value = "page"
    }
    group_wait      = "10s"
    group_interval  = "1m"
    repeat_interval = "1h"
  }

  policy {
    matcher {
      label = "severity"
      match = "="
      value = "ticket"
    }
    repeat_interval = "1d"
  }
}
