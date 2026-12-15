terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws.sandbox]
    }
  }
}

data "aws_vpc" "selected" {
  provider = aws.sandbox
  tags     = { Name = "test-fixture" }
}

output "vpc_id" {
  value = data.aws_vpc.selected.id
}

output "subnet_ids" {
  value = ["subnet-00000000000000001"]
}
