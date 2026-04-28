terraform {
  required_providers {
    mongodbatlas = {
      source  = "mongodb/mongodbatlas"
      version = "~> 2.0"
    }
  }
}

locals {
  # True if any container has dockerLabel["MONGODB_ENABLED"] == "true" (case-insensitive)
  # Label is added if mongodb: enabled: true is set in service spec file
  containerDefinitions = var.service_definition.taskDefinition.containerDefinitions
  mongodb_enabled_container_names = [
    for c in local.containerDefinitions : c.name
    if try(
      trimspace(lower(
        lookup(tomap(try(c.dockerLabels, {})), "MONGODB_ENABLED", "")
      )) == "true",
      false
    )
  ]
  # true if the above finds a container with "mongodb: enabled: true"
  mongodb_atlas = length(local.mongodb_enabled_container_names) > 0
  # the mongodb VPC endpoint ID from SSM param mongo connection data
  mongo_vpc_endpoint_id = try(var.mongo_connection_data.vpc_endpoint_id, "")
}

# get the org_id for the authenticated user
data "mongodbatlas_roles_org_id" "org" {
  count = try(local.mongodb_atlas, false) != false ? 1 : 0
}

# find the project ID based on the current env
data "mongodbatlas_project" "project" {
  count = try(local.mongodb_atlas, false) != false ? 1 : 0

  name = format("saw.%s", var.environment)
}

# get the namespaced cluster in this project
data "mongodbatlas_advanced_cluster" "cluster" {
  count = try(local.mongodb_atlas, false) != false ? 1 : 0

  project_id = data.mongodbatlas_project.project[0].id
  name       = var.gitlab_namespace
}

resource "mongodbatlas_database_user" "atlas_cluster_user" {
  count = try(local.mongodb_atlas, false) != false ? 1 : 0

  username           = aws_iam_role.task_inside.arn
  project_id         = data.mongodbatlas_project.project[0].id
  auth_database_name = "$external"
  aws_iam_type       = "ROLE"

  dynamic "roles" {
    for_each = toset(local.mongodb_enabled_container_names)
    iterator = name
    content {
      role_name     = "readWrite"
      database_name = name.value
    }
  }

  labels {
    key   = "%s"
    value = "%s"
  }

  scopes {
    name = data.mongodbatlas_advanced_cluster.cluster[0].name
    type = "CLUSTER"
  }
}

# get the data of the mongo vpc endpoint so we can find the associated seurity group
data "aws_vpc_endpoint" "mongo_atlas_endpoint" {
  count = try(local.mongodb_atlas, false) != false ? 1 : 0

  id = local.mongo_vpc_endpoint_id
}

# add rule to the mongo vpc endpoint to allow ecs service ingress
# max inbound rule is 60, we might hit this so will need to consider other options
resource "aws_security_group_rule" "name" {
  count = try(local.mongodb_atlas, false) != false ? 1 : 0

  type = "ingress"
  # mongo recommend adding the full range of ports 1024 to 65535 as any can be used by the load
  # balancer and the ports can change at any point 
  # see https://www.mongodb.com/docs/atlas/security-private-endpoint/?cloud-provider=aws#port-ranges-used-for-private-endpoints
  from_port                = 1024
  to_port                  = 65535
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.service_sg.id
  # will fail if we have more than one security group returned
  security_group_id = one(data.aws_vpc_endpoint.mongo_atlas_endpoint[0].security_group_ids)
  description       = format("Allow inbound to mongo VPC endpoint from $s", local.service_name)
}