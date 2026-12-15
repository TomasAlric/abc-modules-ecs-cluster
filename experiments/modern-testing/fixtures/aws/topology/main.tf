terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws.sandbox]
    }
  }
}

module "selection" {
  source    = "./selection"
  providers = { aws.sandbox = aws.sandbox }
}

data "aws_ssm_parameter" "image" {
  provider = aws.sandbox
  name     = "/fixture/ecs/ami"
}

resource "aws_ecs_cluster" "main" {
  provider = aws.sandbox
  name     = "fixture-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

resource "aws_security_group" "nodes" {
  provider    = aws.sandbox
  name        = "fixture-nodes"
  description = "Fixture ECS nodes"
  vpc_id      = module.selection.vpc_id

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["192.0.2.0/24"]
  }
}

resource "aws_launch_template" "nodes" {
  provider               = aws.sandbox
  name                   = "fixture-nodes"
  image_id               = data.aws_ssm_parameter.image.value
  instance_type          = "m7i.large"
  vpc_security_group_ids = [aws_security_group.nodes.id]

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      encrypted             = true
      delete_on_termination = true
      volume_size           = 40
      volume_type           = "gp3"
    }
  }
}

resource "aws_autoscaling_group" "nodes" {
  provider              = aws.sandbox
  name                  = "fixture-nodes"
  min_size              = 1
  max_size              = 4
  desired_capacity      = 2
  vpc_zone_identifier   = module.selection.subnet_ids
  protect_from_scale_in = true

  mixed_instances_policy {
    instances_distribution {
      on_demand_base_capacity                  = 1
      on_demand_percentage_above_base_capacity = 0
      spot_allocation_strategy                 = "price-capacity-optimized"
    }

    launch_template {
      launch_template_specification {
        launch_template_id = aws_launch_template.nodes.id
        version            = tostring(aws_launch_template.nodes.latest_version)
      }

      override {
        instance_type = "m7i.large"
      }

      override {
        instance_type = "m6i.large"
      }
    }
  }
}

resource "aws_ecs_capacity_provider" "nodes" {
  provider = aws.sandbox
  name     = "fixture-capacity"

  auto_scaling_group_provider {
    auto_scaling_group_arn         = aws_autoscaling_group.nodes.arn
    managed_termination_protection = "ENABLED"

    managed_scaling {
      status                    = "ENABLED"
      target_capacity           = 80
      minimum_scaling_step_size = 1
      maximum_scaling_step_size = 2
    }
  }
}

resource "aws_ecs_cluster_capacity_providers" "main" {
  provider           = aws.sandbox
  cluster_name       = aws_ecs_cluster.main.name
  capacity_providers = [aws_ecs_capacity_provider.nodes.name]

  default_capacity_provider_strategy {
    capacity_provider = aws_ecs_capacity_provider.nodes.name
    weight            = 1
    base              = 1
  }
}
