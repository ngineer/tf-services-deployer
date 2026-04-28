locals {
    # checking value coming from deployer module
    ingress_enabled = try(length(local.lattice_config) > 0, false)

    # creating a service_map with name as key to loop over
    lattice_service_map = local.ingress_enabled ? {
        (local.lattice_config.name) = local.lattice_config
    } : {}

    # target group map in order to keep the service name as key
    target_groups = {
        for k, v in local.lattice_service_map :
        k => one(try(v.target_groups, []))
    }

    # map of listener with service name as key added
    listeners_map = merge(
        {},
        [
            for k, v in local.lattice_service_map: {
                for i, listener in v.listeners :
                "${k}-${i}" => {
                    key = k,
                    listener = listener
                }
            }
        ]...
    )

    # map of auth_policy with service name as key added
    authpolicy_map = merge(
      {},
      [
        for k, v in local.lattice_service_map : {
          for i, policy in v.auth_policy : 
          "${k}-${i}" => {
            key = k,
            policy = policy
          }
        }
      ]...
    )

    # map of rules with listener key, service name key. easy to reference
    # in each.key whilst for_each in resource
    rules_map = merge(
        {},
        [
            for k, v in local.lattice_service_map : merge(
                {},
                [
                    for i, listener in v.listeners : {
                        for r, rule in listener.rules :
                        "${k}-${i}=${r}" => {
                            key = k,
                            listener_key = "${k}-${i}"
                            rule = rule
                        }
                    }
                ]...
            )
        ]...
    )
}

# Create a vpc lattice service
resource "aws_vpclattice_service" "main" {
  for_each = local.lattice_service_map

  name = each.value.name
  auth_type = each.value.auth_type
  certificate_arn = try(module.lattice_cert.certificate_arn, null)
  custom_domain_name = each.value.custom_domain_name
  tags = merge(
    local.tags,
    {
        yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )

  depends_on = [ 
    aws_iam_role.ecs_task_execution_role,
    aws_iam_role_policy_attachment.lattice_service_access,
  ]
}

# vpc lattice auth policy
resource "aws_vpclattice_auth_policy" "main" {
  for_each = {
    for k, v in local.lattice_service_map : k => v
    if v.auth_type != "NONE"
  }

  resource_identifier = aws_vpclattice_service.main[each.key].arn
  policy = data.aws_iam_policy_document.lattice_service_auth_policy_document[each.key].json
}

# vpc lattice auth policy document
data "aws_iam_policy_document" "lattice_service_auth_policy_documnet" {
  for_each = local.authpolicy_map

  statement {
    actions = [ 
      "vpc-lattice-svcs:Invoke"
     ]

     effect = each.value.policy.Effect

     resources = [aws_vpclattice_service.main[each.value.key].arn]

     principals {
       type = "*"
       identifiers = ["*"]
     }

     condition {
       test = "StringLike"
       variable = "aws:PrincipalArn"
       values = [each.value.policy.Principal]
     }

     condition {
       test = "StringEquals"
       variable = "vpc-lattice-svcs:RequestMethod"
       values = each.value.policy.RequestMethods
     }
  }
}

# Associate the vpc lattice service with environment
# VPC lattice service network
resource "aws_vpclattice_service_network_service_association" "main" {
  for_each = local.lattice_service_map

  service_identifier = aws_vpclattice_service.main[each.key].id
  service_network_identifier = local.lattice_config.network_identifier
  tags = merge(
    locals.tag,
    {
        yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )
}

# lattice and target group maping
resource "aws_vpclattice_target_group" "main" {
  for_each = local.target_groups

  name = format("%s-tg", local.lattice_config.name)
  type = each.value.type
  tags = merge(
    local.tags,
    {
        Name = format("%s_%s_%s_tg", var.gitlab_namespace, local.cluster_name, local.service_name)
        yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )

  config {
    port = each.value.config.port
    protocol = each.value.config.protocol
    vpc_identifier = each.value.vpc_identifier
    ip_address_type = each.value.ip_address_type
    protocol_version = each.value.protocol_version

    health_check {
      enabled = each.value.health_check.enabled
      health_check_interval_seconds = each.value.health_check.health_check_interval_seconds
      health_check_timeout_seconds = each.value.health_check.health_check_timeout_seconds
      healthy_threshold_count = each.value.health_check.healthy_threshold_count
      path = each.value.health_check.path
      port = each.value.health_check.port
      protocol = each.value.health_check.protocol
      protocol_version = each.value.health_check.protocol_version
      unhealthy_threshold_count = each.value.health_check.threshold_count

      matcher {
        value = each.value.health_check.matcher
      }
    }
  }

  depends_on = [ 
    aws_iam_role.ecs_task_execution_role,
    aws_iam_role_policy_attachment.lattice_service_access,
    aws_vpclattice_service.main
   ]
}

# Listeners for target group association
resource "aws_vpclattice_listener" "main" {
  for_each = local.listeners_map

  service_identifier = aws_vpclattice_service.main[each.value.key].id
  name = each.value.name
  port = each.value.port
  protocol = each.value.protocol

  default_action {
    fixed_response {
      status_code = each.value.listener.default_action_fixedresponse.status_cod
    }
  }
  tags = merge(
    local.tags,
    {
        yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )

  depends_on = [ 
    aws_iam_role.ecs_task_execution_role,
    aws_iam_role_policy_attachment.lattice_service_access,
    aws_vpclattice_service.main
   ]
}

# listener rules to forward to target group
resource "aws_vpclattice_listener_rule" "main" {
  for_each = local.rules_map

  name = format("listener-%s", each.value.rule.priority)
  listener_identifier = aws_vpclattice_listener.main[each.value.listener_key].id
  service_identifier = aws_vpclattice_service.main[each.value.key].id

  priority = each.value.rule.priority

  match {
    http_match {
      path_match {
        match {
            prefix = each.value.rule.path_match.prefix
        }
      }
    }
  }

  action {
    forward {
      target_groups {
        target_group_identifier = aws_vpclattice_target_group.main[each.value.key].id
        weight = "100"
      }
    }
  }
  tags = merge(
    local.tags,
    {
        yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )
}

# Route 53 entry for custom domain name
resource "aws_route53_record" "main" {
  count = local.ingress_enabled == true ? 1 : 0

  zone_id = var.service_definition.network_config.route53_zone_id
  name = local.lattice_config.custom_domain_name
  type = "CNAME"
  ttl = 300

  records = [aws_vpclattice_service.main[local.lattice_config.name].dns_entry[0].domain_name]
}

module "lattice_cert" {
    source = "git::https://mars.gitlab-dedicated.com/mars/universal-credit/pik/infrastructure/tfmod-acm-certificate"

    common_name = local.lattice_config.customer_domain_name
    environment = local.custom_env
}