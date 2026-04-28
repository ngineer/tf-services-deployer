# We always create a security group even if there
# are no rules attached, a we might want to use the
# services SG group as a source in another SG rule
resource "aws_security_group" "service_sg" {
  name_prefix = local.friendly_name
  description = "security group for the ecs service"
  tags = merge(
    locals.tags,
    {
      Name      = format("%s_%s_%s", var.gitlab_namespace, local.cluster_name, local.service_name)
      yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )
  vpc_id = var.service_definition.network_config.vpc_id

  lifecycle {
    create_before_destroy = true
  }
}

# Create a security group rule with an input from root module
resource "aws_security_group_rule" "rules" {
  for_each = var.service_definition.sg_rules

  security_group_id = aws_security_group.service_sg.id

  from_port = each.value.from_port
  to_port   = each.value.to_port
  type      = each.value.type
  protocol  = each.value.protocol

  cidr_blocks              = try(each.value.cidr_blocks, null)
  prefix_list_ids          = local.ingress_enabled == true ? local.lattice_prefix_list_id : try(each.value.prefix_list_id, null)
  source_security_group_id = try(each.value.source_security_group_id, null)
}