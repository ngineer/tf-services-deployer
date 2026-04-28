data "aws_caller_identity" "current" {}

data "aws_ec2_managed_prefix_list" "vpc_lattice" {
  name = "com.amazonaws.eu-west-2.vpc-lattice"
}