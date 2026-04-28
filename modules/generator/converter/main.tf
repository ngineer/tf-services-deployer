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

variable "environment_data" {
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

data "aws_caller_identity" "current" {}

locals {
  subnet_ids = [for s in var.environment_data.vpc.subnet_groups.private : s.id]
  cidr_blocks = [for s in var.environment_data.vpc.subnet_groups.private: s.cidr_block]

  has_ingress_config = contains(keys(var.service_config), "ingress")
  has_custom_sg_rules = contains(keys(var.service_config), "sg_rules")
  create_security_group_rules = local.has_custom_sg_rules || local.has_ingress_config

  create_config_volume = anytrue([ 
    for c in var.service_config.containers : can(c["files"])
  ])

  lattice_account_mapping = {
    "123412341234" = ["123412341234"]
    "123412341234" = ["123412341234"]
    "123412341234" = ["123412341234", "123412341234"]
    "123412341234" = ["123412341234", "123412341234"]
    "123412341234" = ["123412341234", "123412341234"]
    "123412341234" = ["123412341234", "123412341234"]
    "123412341234" = ["123412341234", "123412341234"]
    "123412341234" = ["123412341234", "123412341234"]
  }

  lattice_policy_principals = flatten([[tostring(data.aws_caller_identity.current.account_id)], local.lattice_account_mapping[tostring(data.aws_caller_identity.current.account_id)]])

  config_hashes = {
    for c in var.service_config.containers :
    c.name => [
        for d in [for f in try(c.files, []) : f] : {
            fle = d.file
            content = base64encode(d.content)
        }
    ]
  }

  uuid_string = tostring(uuidv5("oid", var.deployment_namespace))
  unique_lattice_name = join("-", [substr(var.service_name, 0, 25), substr(local.uuid_string, 0, 15)])

  rendered_yaml = templatefile("${path.module}/templates/service-definition.yaml.tftpl", {
    subnet_ids = local.subnet_ids
    gitlab_namespace = var.gitlab_namespace
    service_name = var.service_name
    deployment_namespace = var.deployment_namespace
    service_config = var.service_config
    environment_data = var.environment_data
    secrets_environment = try(coalesce(var.environment_data.sidecar_environment, var.environment_data.environment_name), var.environment_data.environment_name)
    lattice_name = local.unique_lattice_name
    lattice_policy_principals = local.lattice_policy_principals
    alb_config = var.alb_config
    mongo_connection_string = try(var.mongo_connection_data.private_endpoint_srv_strings[0], "")
    application_container_port = try([for e in var.service_config.containers[0].environment : e.value if e.name == "SERVER_PORT"][0], "8080")
    cidr_blocks = local.cidr_blocks
    subnet_ids = local.subnet_ids
    create_security_group_rules = local.create_security_group_rules

    create_config_volume = true
    config_hashes = local.config_hashes

    secrets_sidecar_version = "1.19.3"
  })
}

output "rendered_object" {
    value = yamldecode(local.rendered_yaml)
}

output "rendered_yaml" {
  value = local.rendered_yaml
}

output "lattice_name" {
  value = local.unique_lattice_name
}
