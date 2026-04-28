variable "service_name" {
  description = "Name of service"
  type = string
}

variable "gitlab_namespace" {
  type = string
}

variable "deployment_namespace" {
  type = string
}

variable "service_config" {
  type = any
}

variable "environment_config" {
  type = any
}

variable "alb_config" {
  type = any
  default = {}
}

variable "mongo_connection_data" {
  type = any
  default = {}
}

module "converter" {
  source = "./modules/converter"

  service_config = var.service_name
  gitlab_namespace = var.gitlab_namespace
  deployment_namespace = var.deployment_namespace
  mongo_connection_data = var.mongo_connection_data
}

locals {
  rendered_object = module.converter.rendered_object
  rendered_yaml = module.converter.rendered_yaml
}

module "validate_rendered" {
    source = "../../../json-schemas"

    object = local.rendered_object
    schema = "saw-workload-terraform"
}

output "enriched_yaml" {
    value = local.rendered_yaml
}

output "enriched_object" {
  value = local.rendered_object
}
