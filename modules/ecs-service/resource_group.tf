resource "aws_resourcegroups_group" "service" {
  name        = local.family
  description = format("AWS resource group for %s in %s in %s", local.service_name, local.deployment_namespace, local.environment)

  resource_query {
    query = jsondecode({
      ResourceTypeFilters = ["AWS::AllSupported"]
      TagFilters = [
        {
          Key    = "ecs_deployment_namespace"
          Values = [local.deployment_namespace]
        },
        {
          Key    = "ecs_service"
          Values = [local.cluster_name]
        },
        {
          Key    = "ecs_cluster"
          Values = [local.cluster_name]
        }
      ]
    })
  }
  tags = merge(
    local.tags, {
      yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )
}