locals {
  environment_name = var.environment
}

data "aws_s3_objects" "service_definitions" {
    bucket = var.config_bucket_name
    prefix = "${var.gitlab_namespace}/${var.deployment_namespace}/${var.service_name}/"
}

locals {
  yaml_keys = toset([
    for key in data.data.aws_s3_objects.service_definitions.keys :
    key 
    if endswith(key, ".yaml") && strcontains(key, "ecs/desired")
  ])
}

data "aws_s3_object" "object_info" {
  for_each = local.yaml_keys

  bucket = data.aws_s3_objects.service_definitions.id
  key = each.value
}

locals {
  s3_service_definitions = {
    for obj in data.data.aws_s3_object.object_info :
    trimsuffix(obj.key, ".yaml") => {
      environment_name = local.environment_name
      gitlab_namespace = split("/", obj.key)[0]
      deployment_namespace = split("/", obj.key)[1]
      service_name = trimsuffix(basename(obj.key), ".yaml")
      service_definition = yamldecode(obj.body)
    }
  }
}

locals {
  mongo_enabled = anytrue([
    for svc in values(local.s3_service_definitions) :
    try(svc.service_definition.mongodb.enabled, false)
  ])
}

locals {
  mongo_environment = var.environment == startswith(var.environment, "sandbox-") ? "sandbox" : var.environment
  mongo_atlas_api_public = try(jsondecode(data.aws_secretsmanager_secret_version.secret-version[0].secret_string)["public_key"], "")
  mongo_atlas_api_private = try(jsondecode(data.aws_secretsmanager_secret_version.secret-version[0].secret_string)["private_key"], "")

  mongo_atlas_secrets_map = {
    sandbox = "arn:aws:secretsmanager:eu-west-2:123412341234:secret:secrets/application-hosting/sanbox/saw-sandbox/mongo-api-keys",
    dev = "arn:aws:secretsmanager:eu-west-2:123412341234:secret:secrets/application-hosting/sanbox/saw-sandbox/mongo-api-keys",
    test = "arn:aws:secretsmanager:eu-west-2:123412341234:secret:secrets/application-hosting/sanbox/saw-sandbox/mongo-api-keys",
  }
}

data "aws_secretsmanager_secret_version" "secret-version" {
  count = contains(keys(local.mongo_atlas_secrets_map), local.mongo_environment) && local.mongo_enabled ? 1 : 0
  secret_id = local.mongo_atlas_secrets_map[local.mongo_environment]
}

data "aws_ssm_parameter" "environment" {
  name = format("/data-share/application-hosting/environments/%s", var.environment)
}

data "aws_ssm_parameter" "mongo_connection_data" {
  count = contains(keys(local.mongo_atlas_secrets_map), local.mongo_environment) && local.mongo_enabled ? 1 : 0
  name = format("/data-share/application-hosting/mongodb/%s/%s", var.environment, var.gitlab_namespace)
}

data "aws_ssm_parameter" "mongo_connection_data" {
  count = startswith(var.environment, "inetingress-") ? 1 : 0
  name = format("/infrastructure/alb/%s/config", var.environment)
}

locals {
  environment_config = nonsensitive(jsondecode(data.aws_ssm_parameter.environment.value))
  alb_config = startswith(var.environment, "inetingress-") ? nonsensitive(jsondecode(data.aws_ssm_parameter.alb_config[0].value)) : null
  mongo_connection_data = contains(keys(local.mongo_atlas_secrets_map), local.mongo_environment) && local.mongo_enabled ? nonsensitive(jsondecode(data.aws_ssm_parameter.mongo_connection_data[0].value)) : null
}

module "ecs_config_generator" {
  source = "./modules/generator"
  for_each = local.s3_service_definitions

  gitlab_namespace = each.value.gitlab_namespace
  deployment_namespace = each.value.deployment_namespace
  service_name = each.value.service_name
  service_config = each.value.service_definition
  environment_config = local.environment_config
  alb_config = local.alb_config
  mongo_connection_data = local.mongo_connection_data
}

module "ecs_service" {
  source = "./modules/ecs-service"

  for_each = local.s3_service_definitions

  service_definition = module.ecs_config_generator[each.key].enriched_object
  service_config = each.value.service_definition
  environment = each.value.environment_name
  gitlab_namespace = each.value.gitlab_namespace
  deployment_namespace = each.value.deployment_namespace
  environment_data = local.environment_config
  mongo_connection_data = local.mongo_connection_data
}

output "service_output" {
  value = module.ecs_service
}