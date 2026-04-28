mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account = "123412341234"
    }
  }
}

variables {
  config_bucket_name = "test"
  gitlab_namespace = "example-projects"
  deployment_namespace = "example-projects-feat-123"
  service_name = "test-service"
  service_config = {
    containers = [
        {
            name = "prometheus"
            image = "prom/prometheus:1.2.3"
        }
    ],
    ingress = {
        enabled = true
        port : 443
        health_check : true
        health_check_path : "/-/healthy",
        allowed_consumers = [
            {
                workload_identity = "*",
                workload_account = 123412341234,
                request_methods = [
                    "GET"
                ]
            }
        ]
    }
    sub_group = "APPL"
  }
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
                {
                    id = "subnet-0913f0d9a7b712eea"
                    cidr = "10.120.224.0/23"
                },
                {
                    id = "subnet-018a8374e0328b26a"
                    cidr = "10.120.226.0/23"
                },
                {
                    id = "subnet-0dfc1badbb25bd0f2"
                    cidr = "10.120.228.0/23"
                }
            ]
        }
    }
    logging = {
        log_group_prefix = "sandbox"
    }
  }
  mongo_connection_data = {
    "private_connection_string" : "",
    "private_endpoint_srv_string" : [
        "mongodb+srv://applicatioin-hostings-pl-0.xxx.mongodb.net"
    ],
    "private_link_id" : "69ba9b1120a5127c5af4fab9",
    "private_srv_connection_string" : "",
    "standard_connection_string" : "mongodb://applicatioiin-hosting-shard-00-00.xxxx.mongodb.net:27017,application-hosting-shard-00-01.xxxx.mongodb.net:27017,application-hosting-shard-00-02.xxxx.mongodb.net:27017/?ssl=true\u0026authSource=admin\u0026replicaSet=atlas-xxxx-shard-0",
    "standard_srv_connection_string" : "mongodb+srv://application-hosting.xxxx.mongodb.net",
    "vpc_endpoing_id" : "vpce-0e66c43c115c04B54"
  }
}

run "ensure_pan_runs" {
    
}