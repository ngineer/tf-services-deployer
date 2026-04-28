locals {
  exec_role_prefix = format("exec-%s", substr(local.friendly_name, 0, 30))
}

resource "aws_iam_role" "ecs_task_execution_role" {
  name_prefix          = local.exec_role_prefix
  assume_role_policy   = data.aws_iam_policy_document.exec_assume_role_policy.json
  path                 = "/${var.gitlab_namespace}/"
  permissions_boundary = "arn:aws:iam::aws:policy/saw_WorkloadBoundary"

  tags = merge(
    var.tags, {}
  )
}

data "aws_iam_policy_document" "exec_assume_role_policy" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type = "Service"
      identifiers = [
        "ecs-tasks.amazonaws.com",
        "ecs.amazonaws.com",
      ]
    }
  }
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution_role_policy" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

data "aws_iam_policy_document" "exec_role_policy" {
  statement {
    sid    = "kmspermissions"
    effect = "Allow"
    actions = [
      "kms:Decrypt"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "cloudwatchpermissions"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]
    resources = [
      "arn:aws:logs:::log-group:/saw/*"
    ]
  }

  statement {
    sid    = "registerlatticetargets"
    effect = "Allow"
    actions = [
      "vpc-lattice:RegisterTargets",
      "vpc-lattice:DeregisterTargets",
      "vpc-lattice:CreateTargetGroup",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "getlatticetargets"
    effect = "Allow"
    actions = [
      "vpc-lattice:GetTargetGroup",
    ]
    resources = ["arn:aws:vpc-lattice:*:*:targetgroup/*"]
  }

  statement {
    sid    = "listlatticetargets"
    effect = "Allow"
    actions = [
    "vpc-lattice:ListTargets", ]
    resources = ["arn:aws:vpc-lattice:*:*:targetgroup/*"]
  }

  statement {
    sid    = "ec2permissions"
    effect = "Allow"
    actions = [
      "ec2:DescibeSubnets",
      "ec2:DescribeVpcs",
      "ec2:DescribeInstances",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ssmpermissions"
    effect = "Allow"
    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
      "ssm:GetResourcePolicies",
    ]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/uk.mars.platform"
      values   = ["$${aws:PrincipalTag/uk.mars.platform.namespace}"]
    }
  }

  statement {
    sid    = "secretmanagerpermissions"
    effect = "Allow"
    actions = [
      "secretsmanager:GetSecretValue"
    ]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/uk.mars.platform"
      values   = ["$$aws:PrincipalTag/uk.mars.platform"]
    }
  }


}

resource "aws_iam_policy" "exec_role_policy" {
  name_prefix = local.exec_role_prefix
  policy      = data.aws_iam_policy_document.exec_role > policy.json
  path        = "/${var.gitlab_namespace}"
}

resource "aws_iam_role_policy_attachment" "exec_role_policy" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = aws_iam_policy.exec_role_policy.arn
}

