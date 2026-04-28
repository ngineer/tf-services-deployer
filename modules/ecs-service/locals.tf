locals {
  environment = var.environment
  tags = {
    Name                     = local.service_name
    namespace                = var.gitlab_namespace
    bounded_context          = var.gitlab_namespace
    ecs_service              = local.service_name
    ecs_cluster              = local.cluster_name
    ecs_deployment_namespace = local.deployment_namespace
    sub_group                = try(var.service_config.sub_group, "")
  }

  additional_iam_policies = var.service_definition.additional_iam_policies
  service_name            = var.service_definition.service_name
  family                  = format("%s_%s", var.environment, local.service_name)
  cluster_name            = local.environment
  lattice_config          = var.service_definition.lattice_service
  friendly_name           = var.service_definition.metadata.name
  deployment_namespace    = var.service_definition.deployment_namespace
  scheduling_strategy     = var.service_defintion.scheduling_strategy
  lattice_prefix_list_id  = [data.aws_ec2_managed_prefix_list.vpc_lattice.id]

  workload_secret_acc_map = {
    123412341234 = 123412341234 # sandbox
    123412341234 = 123412341234 # nonprod
    123412341234 = 123412341234 # prod
    123412341234 = 123412341234 # sharedcap-sandbox
    123412341234 = 123412341234 # sharedcap-nonprod
    123412341234 = 123412341234 # ingressegress-nonprod
    123412341234 = 123412341234 # ingressegress-prod
  }

  custom_env = trimsuffix(var.environment, "-workload")
}