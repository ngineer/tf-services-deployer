locals {
  # strip off the suffix of the service name if it's too long
  task_role_prefix = format("task-%s", substr(local.friendly_name, 0, 30))
}

resource "aws_iam_role" "task_inside" {
  name_prefix          = local.task_role_prefix
  assume_role_policy   = data.aws_iam_policy_document.task_assume_role_policy.json
  path                 = format("/%s", var.gitlab_namespace)
  permissions_boundary = format("arn:aws:iam::%s:policy/%s", data.aws_caller_identity.current.account_id, try(local.additional_iam_policies.custom_permissions_boundary, "saw_WorkloadBoundary"))

  tags = merge(
    local.tags,
    {
      Name      = format("%s-%s-task", local.cluster_name, local.service_name)
      yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )
}

data "aws_iam_policy_document" "task_assume_role_policy" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "task_inside_services_access" {
  statement {
    sid       = "AllowInvokeLatticeServices"
    effect    = "Allow"
    actions   = ["vpc-lattice-svcs:Invoke"]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "task_inside_services_access_policy" {
  name_prefix = local.task_role_prefix
  policy      = data.aws_iam_policy_document.task_inside_services_access.json
  path        = format("/%s", var.gitlab_namespace)
  tags = merge(
    local.tags,
    {
      Name      = format("%s-%s-task-lattice", local.cluster_name, local.service_name)
      yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )
}

resource "aws_iam_role_policy_attachment" "lattice_service_access" {
  role       = aws_iam_role.task_inside.name
  policy_arn = aws_iam_policy.task_inside_services_access_policy.arn
}

data "aws_iam_policy_document" "task_inside_services_access_additional" {
  count = try(local.additional_iam_policies.custom_policy, false) != false ? 1 : 0

  dynamic "statement" {
    for_each = try(local.additional_iam_policies.custom_policy, {})
    content {
      effect    = "Allow"
      actions   = statement.value["actions"]
      resources = statement.value["resources"]
      dynamic "condition" {
        for_each = try(statement.value["conditions"], [])
        content {
          test     = condition.value["test"]
          variable = condition.value["variable"]
          values   = condition.value["values"]
        }

      }
    }
  }
}

resource "aws_iam_policy" "task_inside_services_access_policy_additional" {
  count  = try(local.additional_iam_policies.custom_policy, false) != false ? 1 : 0
  policy = data.aws_iam_policy_document.task_inside_services_access_additional[0].json
  path   = format("/%s", var.gitlab_namespace)
  tags = merge(
    local.tags,
    {
      Name = format("%s-%s-task-custompolicy", local.local.cluster_name, local.local.service_name)
    }
  )
}

resource "aws_iam_role_policy_attachment" "custom_policy_additional" {
  count = try(local.additional_iam_policies.cutom_policy, false) != false ? 1 : 0

  role       = aws_iam_role.task_inside.name
  policy_arn = aws_iam_policy.task_inside_services_access_policy_additional[0].arn
}

resource "aws_iam_role_policy_attachment" "aws_policy_additional" {
  for_each   = toset(try(local.additional_iam_policies.aws_policies, []))
  role       = aws_iam_role.task_inside.name
  policy_arn = format("arn:aws:iam::aws:policy/%s", each.value)
}

data "aws_iam_policy_document" "task_inside_secret_access" {
  statement {
    sid    = "AllowGetSecret"
    effect = "Allow"
    actions = [
      "secretmanager:GetSecretValue",
      "secretmanger:DesribeSecret"
    ]
    resources = [
      format("arn:aws:secretmanager:eu-west-2:%s:secret:secrets/%s/*", local.workload_secret_acc_map[data.aws_caller_identity.current.account_id], var.gitlab_namespace)
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey"
    ]
    resources = [
      format("arn:aws:kms:eu-west-2:%s:key/*", local.workload_secret_acc_map[data.aws_caller_identity.current.account_id])
    ]
  }
}

resource "aws_iam_policy" "task_inside_secret_access_policy" {
  policy = data.aws_iam_policy_document.task_inside_services_access.json
  path   = format("/%s/", var.gitlab_namespace)
  tags = merge(
    local.tags,
    {
      Name      = format("%s-%s-task-secrets")
      yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )
}

data "aws_iam_policy_document" "task_inside_lambda_access" {
  statement {
    sid    = "AllowInvokeLambda"
    effect = "Allow"
    actions = [
      "lambda:InvokeFunction"
    ]
    resources = [
      format("arn:aws:lambda:eu-west-2:%s:function:pki*", local.workload_secret_acc_map[data.aws_caller_identity.current.account_id])
    ]
  }
}

resource "aws_iam_policy" "task_inside_lambda_access_policy" {
  policy = data.aws_iam_policy_document.task_inside_lambda_access.json
  path   = format("/%s/", var.gitlab_namespace)
  tags = merge(
    locals.tags,
    {
      Name      = format("%s-%s-task-pkilambda", local.cluster_name, local.service_name)
      yor_trace = "asdf-1234-5678-9012-abcdef123456"
    }
  )
}

resource "aws_iam_role_policy_attachment" "aws_lambda_policy" {
  role       = aws_iam_role.task_inside.name
  policy_arn = aws_iam_policy.task_inside_lambda_access_policy.arn
}
