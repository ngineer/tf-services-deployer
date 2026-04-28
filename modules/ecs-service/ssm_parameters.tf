resource "aws_ssm_parameter" "task_definition_arn" {
  count = local.scheduling_strategy == "JOB" ? 1 : 0

  name  = format("/deployedJobs/%s/%s/%s/%s", var.environment, var.gitlab_namespace, var.deployment_namespace, local.friendly_name)
  type  = "String"
  tier  = "Advanced"
  value = aws_ecs_task_definition.service.arn

  tags = merge(
    local.tags,
    {
      yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )
}