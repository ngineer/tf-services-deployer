resource "aws_ecs_task_definition" "service" {
  family                   = local.family
  requires_compatibilities = var.service_definition.taskDefinition.requiresCompatibilities
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn
  container_definitions    = jsonencode((var.service_definition.taskDefinition.containerDefinitions))
  task_role_arn            = aws_iam_role.task_inside.arn
  network_mode             = var.service_definition.taskDefinition.networkMode

  dynamic "volume" {
    for_each = var.service_definition.taskDefinition.volumes
    content {
      name                = volume.value.name
      configure_at_launch = volume.value.configureAtLaunch
      docker_volume_configuration {
        scope  = "task"
        driver = "local"
        driver_opts = {
          "type"   = "tmpfs"
          "device" = "tmpfs"
          "o"      = "size=100m,uid=65532,gid=65532"
        }
      }
    }
  }

  tags = merge(
    var.tags,
    {
      yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )
}

resource "aws_ecs_service" "app" {
  count = local.scheduling_strategy != "JOB" ? 1 : 0

  name                   = local.service_name
  cluster                = local.cluster_name
  task_definition        = aws_ecs_task_definition.service.arn
  desired_count          = var.service_definition.scaling.initial_size
  scheduling_strategy    = local.scheduling_strategy
  enable_execute_command = var.service_definition.enable_execute_command
  propagate_tags         = "SERVICE"
  wait_for_steady_state  = true

  dynamic "capacity_provider_strategy" {
    for_each = local.scheduling_strategy == "REPLICA" ? toset(["true"]) : toset([])
    content {
      base              = 0
      capacity_provider = format("%s-default", local.cluster_name)
      weight            = 1
    }
  }
  launch_type = local.scheduling_strategy == "DAEMON" ? "EC2" : null

  deployment_circuit_breaker {
    enable   = true
    rollback = false
  }

  network_configuration {
    subnets = var.service_definition.network_config.subnet_ids
    security_groups = [
      aws_security_group.service_sg.id,
      var.service_definition.network_config.cluster_sg,
    ]
  }

  dynamic "vpc_lattice_configuration" {
    for_each = local.lattice_config
    content {
      role_arn         = aws_iam_role.ecs_task_execution_role.arn
      target_group_arn = aws_vpclattice_target_group.main[local.lattice_config.name].arn
      port_name        = local.lattice_config.port_name
    }
  }

  dynamic "load_balancer" {
    for_each = var.service_definition.load_balancer != null ? var.service_definition.load_balancer : {}
    content {
      target_group_arn = load_balancer.value.target_group_arn
      container_name   = load_balancer.value.container_name
      container_port   = load_balancer.value.container_port
    }
  }

  tags = merge(
    var.tags,
    {
      yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )

  depends_on = [
    aws_ecs_task_definition.service,
    aws_iam_role.ecs_task_execution_role,
    aws_iam_role.task_inside,
    aws_iam_role_policy_attachment.ecs_task_execution_role_policy,
    aws_iam_role_policy_attachment.exec_role_policy,
    aws_iam_role_policy_attachment.lattice_services_access,
    time_sleep.wait_for_iam
  ]

  lifecycle {
    ignore_changes = [
      desired_count,
    ]
  }
}

