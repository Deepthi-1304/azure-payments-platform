# 1) Any payments pod in CrashLoopBackOff (log-based, from Container Insights).
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "crashloop" {
  name                 = "alert-${var.name}-crashloop"
  location             = var.location
  resource_group_name  = var.resource_group_name
  scopes               = [var.log_analytics_workspace_id]
  severity             = 1
  evaluation_frequency = "PT5M"
  window_duration      = "PT10M"
  description          = "A pod in the payments namespace is crash-looping or cannot pull its image. See docs/runbooks/crashloop.md"
  tags                 = var.tags

  criteria {
    query                   = <<-KQL
      KubePodInventory
      | where Namespace == "payments"
      | where ContainerStatusReason in ("CrashLoopBackOff", "ImagePullBackOff", "ErrImagePull")
      | summarize crashing = dcount(Name)
    KQL
    time_aggregation_method = "Maximum"
    metric_measure_column   = "crashing"
    operator                = "GreaterThan"
    threshold               = 0
  }

  action {
    action_groups = [var.action_group_id]
  }
}

# 2) AKS node CPU high.
resource "azurerm_monitor_metric_alert" "node_cpu" {
  name                = "alert-${var.name}-node-cpu"
  resource_group_name = var.resource_group_name
  scopes              = [var.aks_id]
  description         = "Average node CPU above 80% for 15 minutes."
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = var.tags

  criteria {
    metric_namespace = "Insights.Container/nodes"
    metric_name      = "cpuUsagePercentage"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 80
    skip_metric_validation = true
  }

  action {
    action_group_id = var.action_group_id
  }
}

# 3) Database CPU high.
resource "azurerm_monitor_metric_alert" "db_cpu" {
  name                = "alert-${var.name}-db-cpu"
  resource_group_name = var.resource_group_name
  scopes              = [var.database_id]
  description         = "PostgreSQL CPU above 80% for 15 minutes."
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = var.tags

  criteria {
    metric_namespace = "Microsoft.DBforPostgreSQL/flexibleServers"
    metric_name      = "cpu_percent"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 80
  }

  action {
    action_group_id = var.action_group_id
  }
}

# 4) Database storage nearly full.
resource "azurerm_monitor_metric_alert" "db_storage" {
  name                = "alert-${var.name}-db-storage"
  resource_group_name = var.resource_group_name
  scopes              = [var.database_id]
  description         = "PostgreSQL storage above 85%."
  severity            = 2
  frequency           = "PT15M"
  window_size         = "PT1H"
  tags                = var.tags

  criteria {
    metric_namespace = "Microsoft.DBforPostgreSQL/flexibleServers"
    metric_name      = "storage_percent"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 85
  }

  action {
    action_group_id = var.action_group_id
  }
}
