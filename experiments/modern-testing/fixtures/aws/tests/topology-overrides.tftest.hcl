mock_provider "aws" {
  alias = "sandbox"

  mock_resource "aws_autoscaling_group" {
    defaults = {
      arn = "arn:aws:autoscaling:us-east-1:000000000000:autoScalingGroup:00000000-0000-0000-0000-000000000001:autoScalingGroupName/fixture-nodes"
    }
  }

  mock_resource "aws_security_group" {
    defaults = {
      id = "sg-00000000000000001"
    }
  }
}

run "apply_isolated_overrides" {
  command = apply

  module {
    source = "./topology"
  }

  providers = { aws.sandbox = aws.sandbox }

  override_resource {
    target = aws_launch_template.nodes
    values = { id = "lt-00000000000000002", latest_version = 8 }
  }

  override_data {
    target = data.aws_ssm_parameter.image
    values = { value = "ami-00000000000000002" }
  }

  override_module {
    target  = module.selection
    outputs = { vpc_id = "vpc-00000000000000002", subnet_ids = ["subnet-00000000000000002"] }
  }

  assert {
    condition     = aws_launch_template.nodes.latest_version == 8 && one(one(one(aws_autoscaling_group.nodes.mixed_instances_policy).launch_template).launch_template_specification).launch_template_id == "lt-00000000000000002"
    error_message = "The launch-template override must propagate to the ASG."
  }

  assert {
    condition     = nonsensitive(aws_launch_template.nodes.image_id) == "ami-00000000000000002"
    error_message = "The SSM override must propagate to the launch template."
  }

  assert {
    condition     = aws_security_group.nodes.vpc_id == "vpc-00000000000000002" && contains(aws_autoscaling_group.nodes.vpc_zone_identifier, "subnet-00000000000000002")
    error_message = "The module override must change the VPC and subnet at the callers."
  }
}
