locals {
  name_prefix = "${var.project_name}-${var.environment}"

  child_alarm_names = concat(
    [for a in aws_cloudwatch_metric_alarm.lambda_error_rate : a.alarm_name],
    [for a in aws_cloudwatch_metric_alarm.lambda_duration_p99 : a.alarm_name],
    [for a in aws_cloudwatch_metric_alarm.lambda_throttles : a.alarm_name],
    [aws_cloudwatch_metric_alarm.api_gateway_5xx.alarm_name],
  )

  composite_rule = join(" OR ", [for name in local.child_alarm_names : "ALARM(\"${name}\")"])

  log_groups_query_sources = join(" | ", [
    for lg in values(var.lambda_log_group_names) : "SOURCE '${lg}'"
  ])
}

# -----------------------------------------------------------------------------
# SNS Topic & Optional Email Subscription for Alarms
# -----------------------------------------------------------------------------
#trivy:ignore:AVD-AWS-0136
resource "aws_sns_topic" "alerts" {
  name              = "${local.name_prefix}-alerts"
  kms_master_key_id = "alias/aws/sns"
}

resource "aws_sns_topic_subscription" "email" {
  count = var.alert_email != "" ? 1 : 0

  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# -----------------------------------------------------------------------------
# Lambda Alarms (Error Rate %, Duration P99, Throttles)
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_metric_alarm" "lambda_error_rate" {
  for_each = var.lambda_function_names

  alarm_name          = "${each.value}-error-rate"
  alarm_description   = "Triggers when ${each.value} error rate exceeds ${var.lambda_error_rate_threshold_percent}% (2 of 3 minutes)."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  threshold           = var.lambda_error_rate_threshold_percent
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  metric_query {
    id          = "error_rate"
    expression  = "IF(invocations > 0, errors * 100 / invocations, 0)"
    label       = "Error Rate (%)"
    return_data = true
  }

  metric_query {
    id = "errors"
    metric {
      metric_name = "Errors"
      namespace   = "AWS/Lambda"
      period      = 60
      stat        = "Sum"
      dimensions = {
        FunctionName = each.value
      }
    }
  }

  metric_query {
    id = "invocations"
    metric {
      metric_name = "Invocations"
      namespace   = "AWS/Lambda"
      period      = 60
      stat        = "Sum"
      dimensions = {
        FunctionName = each.value
      }
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "lambda_duration_p99" {
  for_each = var.lambda_function_names

  alarm_name                            = "${each.value}-duration-p99"
  alarm_description                     = "Triggers when ${each.value} P99 duration exceeds ${var.lambda_duration_p99_threshold_ms}ms."
  comparison_operator                   = "GreaterThanThreshold"
  evaluation_periods                    = 3
  datapoints_to_alarm                   = 2
  metric_name                           = "Duration"
  namespace                             = "AWS/Lambda"
  period                                = 60
  extended_statistic                    = "p99"
  threshold                             = var.lambda_duration_p99_threshold_ms
  treat_missing_data                    = "notBreaching"
  evaluate_low_sample_count_percentiles = "ignore"
  alarm_actions                         = [aws_sns_topic.alerts.arn]
  ok_actions                            = [aws_sns_topic.alerts.arn]

  dimensions = {
    FunctionName = each.value
  }
}

resource "aws_cloudwatch_metric_alarm" "lambda_throttles" {
  for_each = var.lambda_function_names

  alarm_name          = "${each.value}-throttles"
  alarm_description   = "Triggers when ${each.value} experiences invocation throttling."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 1
  metric_name         = "Throttles"
  namespace           = "AWS/Lambda"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    FunctionName = each.value
  }
}

# -----------------------------------------------------------------------------
# API Gateway 5XX Alarm
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_metric_alarm" "api_gateway_5xx" {
  alarm_name          = "${local.name_prefix}-apigw-5xx"
  alarm_description   = "Triggers when API Gateway returns 5XX server errors."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  metric_name         = "5XXError"
  namespace           = "AWS/ApiGateway"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    ApiName = var.api_gateway_name
    Stage   = var.environment
  }
}

# -----------------------------------------------------------------------------
# Composite Service Health Alarm
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_composite_alarm" "service_health" {
  alarm_name        = "${local.name_prefix}-service-health"
  alarm_description = "Aggregated health alarm across Lambda microservices and API Gateway."
  alarm_rule        = local.composite_rule
  alarm_actions     = [aws_sns_topic.alerts.arn]
  ok_actions        = [aws_sns_topic.alerts.arn]

  depends_on = [
    aws_cloudwatch_metric_alarm.lambda_error_rate,
    aws_cloudwatch_metric_alarm.lambda_duration_p99,
    aws_cloudwatch_metric_alarm.lambda_throttles,
    aws_cloudwatch_metric_alarm.api_gateway_5xx,
  ]
}

# -----------------------------------------------------------------------------
# CloudWatch Dashboard
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${local.name_prefix}-observability"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          title   = "Lambda Invocations & Errors"
          region  = var.aws_region
          stat    = "Sum"
          period  = 60
          view    = "timeSeries"
          stacked = false
          metrics = [
            for svc, fn in var.lambda_function_names : [
              "AWS/Lambda", "Invocations", "FunctionName", fn, { label = "${svc} Invocations" }
            ]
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
          title   = "Lambda Errors & Throttles"
          region  = var.aws_region
          stat    = "Sum"
          period  = 60
          view    = "timeSeries"
          stacked = false
          metrics = concat(
            [
              for svc, fn in var.lambda_function_names : [
                "AWS/Lambda", "Errors", "FunctionName", fn, { label = "${svc} Errors" }
              ]
            ],
            [
              for svc, fn in var.lambda_function_names : [
                "AWS/Lambda", "Throttles", "FunctionName", fn, { label = "${svc} Throttles" }
              ]
            ]
          )
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          title   = "Lambda Duration Percentiles (p50 / p90 / p99)"
          region  = var.aws_region
          period  = 60
          view    = "timeSeries"
          stacked = false
          metrics = concat(
            [
              for svc, fn in var.lambda_function_names : [
                "AWS/Lambda", "Duration", "FunctionName", fn, { stat = "p50", label = "${svc} p50" }
              ]
            ],
            [
              for svc, fn in var.lambda_function_names : [
                "AWS/Lambda", "Duration", "FunctionName", fn, { stat = "p90", label = "${svc} p90" }
              ]
            ],
            [
              for svc, fn in var.lambda_function_names : [
                "AWS/Lambda", "Duration", "FunctionName", fn, { stat = "p99", label = "${svc} p99" }
              ]
            ]
          )
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          title   = "API Gateway Requests, 4XX, 5XX & P99 Latency"
          region  = var.aws_region
          period  = 60
          view    = "timeSeries"
          stacked = false
          metrics = [
            ["AWS/ApiGateway", "Count", "ApiName", var.api_gateway_name, "Stage", var.environment, { stat = "Sum", label = "Requests" }],
            ["AWS/ApiGateway", "4XXError", "ApiName", var.api_gateway_name, "Stage", var.environment, { stat = "Sum", label = "4XX Errors" }],
            ["AWS/ApiGateway", "5XXError", "ApiName", var.api_gateway_name, "Stage", var.environment, { stat = "Sum", label = "5XX Errors" }],
            ["AWS/ApiGateway", "Latency", "ApiName", var.api_gateway_name, "Stage", var.environment, { stat = "p99", label = "Latency p99 (ms)", yAxis = "right" }]
          ]
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 12
        width  = 24
        height = 6
        properties = {
          title  = "Recent Structured Lambda Logs & X-Ray Trace IDs"
          region = var.aws_region
          query  = "${local.log_groups_query_sources} | fields @timestamp, service, level, message, xray_trace_id, cold_start | sort @timestamp desc | limit 50"
          view   = "table"
        }
      }
    ]
  })
}
