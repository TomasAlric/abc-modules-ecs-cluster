mock_provider "aws" {
  alias           = "sandbox"
  override_during = plan

  mock_resource "aws_ecs_cluster" {
    defaults = {
      arn = "arn:aws:ecs:us-east-1:000000000000:cluster/fixture-cluster"
    }
  }

  mock_resource "aws_launch_template" {
    defaults = {
      id             = "lt-00000000000000001"
      latest_version = 3
    }
  }

  mock_resource "aws_security_group" {
    defaults = {
      id = "sg-00000000000000001"
    }
  }

  mock_resource "aws_autoscaling_group" {
    defaults = {
      arn = "arn:aws:autoscaling:us-east-1:000000000000:autoScalingGroup:00000000-0000-0000-0000-000000000001:autoScalingGroupName/fixture-nodes"
    }
  }

  mock_data "aws_vpc" {
    defaults = { id = "vpc-00000000000000001" }
  }

  mock_data "aws_ssm_parameter" {
    defaults = { value = "ami-00000000000000001" }
  }
}

run "plan_topology" {
  command = plan

  module {
    source = "./topology"
  }

  providers = { aws.sandbox = aws.sandbox }

  assert {
    condition     = aws_ecs_cluster.main.arn == "arn:aws:ecs:us-east-1:000000000000:cluster/fixture-cluster"
    error_message = "The ECS ARN must be known from mock_resource during plan."
  }

  assert {
    condition     = one(aws_ecs_cluster.main.setting).value == "enabled" && aws_ecs_cluster_capacity_providers.main.cluster_name == aws_ecs_cluster.main.name && contains(aws_ecs_cluster_capacity_providers.main.capacity_providers, aws_ecs_capacity_provider.nodes.name)
    error_message = "The cluster must enable Container Insights and attach the custom capacity provider."
  }

  assert {
    condition     = nonsensitive(aws_launch_template.nodes.image_id) == "ami-00000000000000001"
    error_message = "The launch template must consume the mocked SSM AMI."
  }

  assert {
    condition     = one(aws_launch_template.nodes.metadata_options).http_tokens == "required" && one(aws_launch_template.nodes.metadata_options).http_put_response_hop_limit == 1
    error_message = "The launch template must require IMDSv2 with hop limit 1."
  }

  assert {
    condition     = one(one(aws_launch_template.nodes.block_device_mappings).ebs).encrypted == "true" && one(one(aws_launch_template.nodes.block_device_mappings).ebs).volume_type == "gp3" && one(one(aws_launch_template.nodes.block_device_mappings).ebs).volume_size == 40
    error_message = "The launch template must use an encrypted 40 GiB gp3 root volume."
  }

  assert {
    condition     = aws_security_group.nodes.vpc_id == "vpc-00000000000000001" && one(aws_security_group.nodes.egress).to_port == 443 && contains(aws_launch_template.nodes.vpc_security_group_ids, "sg-00000000000000001")
    error_message = "The VPC mock and HTTPS security group must feed the topology."
  }

  assert {
    condition     = aws_autoscaling_group.nodes.min_size == 1 && aws_autoscaling_group.nodes.desired_capacity == 2 && aws_autoscaling_group.nodes.max_size == 4 && aws_autoscaling_group.nodes.protect_from_scale_in
    error_message = "The ASG must preserve fixture capacity and scale-in protection."
  }

  assert {
    condition     = one(one(aws_autoscaling_group.nodes.mixed_instances_policy).instances_distribution).spot_allocation_strategy == "price-capacity-optimized" && one(one(aws_autoscaling_group.nodes.mixed_instances_policy).instances_distribution).on_demand_base_capacity == 1
    error_message = "The ASG must prefer the configured Spot strategy with one On-Demand instance."
  }

  assert {
    condition     = one(one(one(aws_autoscaling_group.nodes.mixed_instances_policy).launch_template).launch_template_specification).version == "3" && length(one(one(aws_autoscaling_group.nodes.mixed_instances_policy).launch_template).override) == 2
    error_message = "The ASG must use the planned launch-template version and both instance types."
  }

  assert {
    condition     = one(aws_ecs_capacity_provider.nodes.auto_scaling_group_provider).auto_scaling_group_arn == aws_autoscaling_group.nodes.arn && one(one(aws_ecs_capacity_provider.nodes.auto_scaling_group_provider).managed_scaling).target_capacity == 80
    error_message = "The capacity provider must reference the ASG and configure managed scaling."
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
