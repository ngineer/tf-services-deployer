output "service_sg" {
  description = "Service specific security group id"
  value       = aws_security_group.service_sg.id
}

output "exec_role_arn" {
  description = "ECS Execution role ARN"
  value       = aws_iam_role.ecs_task_execution_role.arn
}

output "task_role_arn" {
  description = "ECS task role arn"
  value       = aws_iam_role.task_inside.arn
}

output "domain_name" {
  description = "Domain name of the VPC lattice service"
  value       = try(aws_route53_record.main[0].fqdn, "")
}

output "task_definition_arn" {
  description = "task definition arn"
  value       = aws_ecs_task_definition.service.arn
}

output "resource_group_arn" {
  description = "Resource group arn for the service"
  value       = aws_resourcegroups_group.service.arn
}

output "certificate_arn" {
  description = "ACM certificate arn"
  value       = module.lattice_cert.certificate_arn
}