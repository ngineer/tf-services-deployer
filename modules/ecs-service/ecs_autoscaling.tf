locals {
  autoscaling_min_size = try(var.service_definition.scaling.min_size, 3)
  autoscaling_max_size = try(var.service_definition.scaling.max_size, 3)

  min_max_match = local.autoscaling_max_size == local.autoscaling_min_size

  not_replica_strategy = local.scheduling_strategy != "REPLICA"

  enable_autoscaling = local.min_max_match || local.not_replica_strategy ? 0 : 1
}

resource "aws_appautoscaling_target" "ecs_target" {
  count = local.enable_autoscaling

  max_capacity       = local.autoscaling_max_size
  min_capacity       = local.autoscaling_min_size
  resource_id        = "service/${local.environment}/${aws_ecs_service.app[0].name}"
  scalable_dimension = "ecs::service:DesiredCount"
  service_namespace  = "ecs"
  tags = merge(
    var.tags,
    {
      yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )

  lifecycle {
    precondition {
      condition     = local.autoscaling_max_size >= local.autoscaling_min_size
      error_message = "Autoscaling max size should be greater than min size"
    }
  }
}

resource "aws_appautoscaling_policy" "ecs_policy" {
  count = local.enable_autoscaling

  name               = "scale-up"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs_target[0].resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target[0].scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs_target[0].service_namespace

  target_tracking_scaling_policy_configuration {
    target_value      = 75
    scale_in_cooldown = 30
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
  }
}