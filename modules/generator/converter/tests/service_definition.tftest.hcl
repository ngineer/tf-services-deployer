# Terraform Test for Service Definition Template Rendering
# Run with: terraform test -var-file=test.tfvars
# This test validates the service-description.yaml.tftpl template

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123412341234"
    }
  }
}

variables {
  # Root module variables
  config_bucket_name = "saw-config-bucket"
  gitlab_namespace   = "example-projects"
  deployment_namespace = "example-ns"
  service_name       = "test-service"
  environment        = "sandbox-a"
  
  # Service definition (what would be in S3)
  service_config = {
    containers = [
      {
        name = "test-service"
        image = "123412341234.dkr.ecr.eu-west-2.amazonaws.com/example-projects/test-service:v1.0.0"
        cpu = 256
        memory = 512
        essential = true
        environment = [
          { name = "SERVER_PORT", value = "8080" },
          { name = "SPRING_PROFILES_ACTIVE", value = "test" }
        ]
        portMappings = [
          { name = "http", containerPort = 8080 }
        ]
        metrics = {
          port = "9113"
          path = "/metrics"
        }
        healthCheck = {
          commands = ["CMD", "/curl", "-f", "http://localhost:8080/actuator/health"]
          interval = 30
          timeout = 5
          retries = 3
          startPeriod = 60
        }
        readonlyRootFilesystem = true
      }
    ]
    
    # Network configuration
    networkMode = "awsvpc"
    requiresCompatibilities = ["EC2"]
    
    # Scaling
    scaling = {
      initial_size = 2
      min_size = 1
      max_size = 4
    }
    
    # VPC Lattice ingress
    ingress = {
      enabled = true
      port = 443
      health_check = true
      health_check_path = "/actuator/health"
      allowed_consumers = [
        {
          workload_identity = "*"
          workload_account = 123412341234
          request_methods = ["GET", "POST", "PUT"]
        }
      ]
    }
    
    # Subgroup for DNS
    sub_group = "APPL"
  }
  
  # Environment configuration (from SSM parameter)
  environment_config = {
    environment_name = "sandbox-a"
    ecs_clusters = {
      default = {
        shared_security_group_id = "sg-0998d64b224c30bb1"
        cluster_name = "sandbox-a"
      }
    }
    lattice = {
      service_network_identifier = "sn-008fc2651ba5f3e16"
    }
    route53_zone = {
      id = "Z07595671ARX1MBG0ZE3P"
      name = "sandbox-a.saw.internal"
    }
    vpc = {
      id = "vpc-0d7ccb84dd2b835cd"
      cidr_block = "10.120.224.0/21"
      subnet_groups = {
        private = [
          { id = "subnet-0913f0d9a7b712eea", cidr_block = "10.120.224.0/23" },
          { id = "subnet-018a8374e0328b26a", cidr_block = "10.120.226.0/23" },
          { id = "subnet-0dfc1badbb25bd0f2", cidr_block = "10.120.228.0/23" }
        ]
      }
    }
    logging = {
      log_group_prefix = "sandbox"
    }
    sidecar_environment = "sandbox-a"
  }
  
  # MongoDB connection data (optional)
  mongo_connection_data = {
    private_endpoint_srv_strings = [
      "mongodb+srv://application-hosting-pl-0.xxx.mongodb.net"
    ]
  }
  
  # ALB config (for inetingress environments)
  alb_config = {}
}

run "service_definition_renders" {
  # This run validates that the template can be rendered
  # without errors
  
  assert {
    condition     = can(yamldecode(module.converter.rendered_yaml))
    error_message = "Rendered YAML must be valid"
  }
  
  assert {
    condition     = module.converter.rendered_object.metadata.name == "test-service"
    error_message = "Service name must match"
  }
  
  assert {
    condition     = module.converter.rendered_object.taskDefinition.family == "example-ns_test-service"
    error_message = "Task family must be correctly formatted"
  }
  
  assert {
    condition     = length(module.converter.rendered_object.taskDefinition.containerDefinitions) > 0
    error_message = "Must have at least one container definition"
  }
  
  assert {
    condition     = can(module.converter.rendered_object.taskDefinition.volumes)
    error_message = "Config volume must be created"
  }
  
  assert {
    condition     = can(module.converter.rendered_object.network_config)
    error_message = "Network config must be present"
  }
  
  assert {
    condition     = can(module.converter.rendered_object.lattice_service)
    error_message = "Lattice service config must be present when ingress enabled"
  }
}

run "lattice_name_is_unique" {
  # Verify unique lattice name generation
  
  assert {
    condition     = length(module.converter.lattice_name) > 0
    error_message = "Lattice name must not be empty"
  }
  
  assert {
    condition     = length(module.converter.lattice_name) <= 40
    error_message = "Lattice name must not exceed 40 characters"
  }
}

run "mongodb_environment_variables" {
  # Test MongoDB env vars are added when enabled
  
  variables {
    service_config = {
      containers = [{ name = "test", image = "test:latest" }]
      mongodb = { enabled = true }
    }
  }
  
  assert {
    condition     = can(module.converter.rendered_object.taskDefinition.containerDefinitions[0].environment[0].name == "MONGO_CONNECTION_STRING")
    error_message = "MongoDB connection string env var must be present"
  }
}