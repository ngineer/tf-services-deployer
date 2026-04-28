variable "service_definition" {
  description = "The enriched service definition passed from tfmod-ecs-service-generator"
  type = object({
    metadata = object({
      gitlab_namespace     = string
      deployment_namespace = string
      name                 = string
      ecs_service_name     = string
      labels               = optional(any)
    })
    enable_execute_command = optional(string, false)

    scheduling_strategy = optional(string, "REPLICA")
    scaling = optional(object({
      initial_size = optional(number)
      min_size     = optional(number)
      max_size     = optional(number)
    }), { initial_size = 1 })

    network_config = object({
      vpc_id          = string
      cluster_sg      = string
      subnet_ids      = list(string)
      route53_zone_id = string
    })

    sg_rules = optional(map(object({
      type        = string
      from_port   = number
      to_port     = number
      protocol    = string
      cide_blocks = list(string)
    })), {})

    load_balancer = optional(map(object({
      target_group_arn = string
      container_name   = string
      container_port   = number
    })), {})

    launch_type = optional(string)
    taskDefinition = object({
      family               = string
      containerDefinitions = any
      # optional
      networkMode             = optional(string, "awsvpc")
      requiresCompatibilities = optional(list(string), ["EC2"])
      secret-volume           = optional(any, {})
      volumes = optional(list(object({
        name              = string
        configureAtLaunch = optional(bool, false)
        hostPath          = optional(string)
      })), [])
    })

    mongodb                 = optional(string, "enabled")
    lattice_service         = optional(any, {})
    additional_iam_policies = optional(any, {})
  })
}

variable "gitlab_namespace" {
  description = "Gitlab namespace"
  type        = string
}

variable "environment" {
  description = "Environment we're deploying to"
  type        = string
}

variable "deployment_namespace" {
  description = "Deployment namespace we're deploying to"
  type        = string
}

variable "service_config" {
  description = "The configuration of the service i.e. the contents of the yaml definition"
  type        = any
}

variable "environment_data" {
  description = "Environment configuration data from parameter store"
  type        = any
  default     = {}
}

variable "mongo_connection_data" {
  description = "MongoDB connection string"
  type        = any
  default     = {}
}

variable "tags" {
  description = "Default tags"
  type        = map()
  default     = {}
}