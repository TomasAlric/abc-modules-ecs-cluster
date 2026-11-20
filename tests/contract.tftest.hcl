variables {
  cluster_name = "ecs-poc"
}

run "defaults" {
  command = plan
  assert {
    condition     = output.cluster.name == "ecs-poc" && output.cluster.capacity_provider == "EC2" && output.cluster.bottlerocket_version == "1.24.0" && output.cluster.architecture == "x86_64" && output.cluster.desired_capacity == 2 && output.cluster.min_size == 1 && output.cluster.max_size == 4 && output.cluster.container_insights == true && length(output.cluster.tags) == 0
    error_message = "O contrato default de v6.0.0 mudou."
  }
}

run "invalid_cluster_name" {
  command = plan
  variables {
    cluster_name = "Invalid_Name"
  }
  expect_failures = [var.cluster_name]
}


run "fargate_provider" {
  command = plan
  variables {
    capacity_provider = "FARGATE"
  }
  assert {
    condition     = output.cluster.capacity_provider == "FARGATE"
    error_message = "Deve aceitar FARGATE como capacity_provider."
  }
}

run "fargate_spot_provider" {
  command = plan
  variables {
    capacity_provider = "FARGATE_SPOT"
  }
  assert {
    condition     = output.cluster.capacity_provider == "FARGATE_SPOT"
    error_message = "Deve aceitar FARGATE_SPOT como capacity_provider."
  }
}

run "invalid_capacity_provider" {
  command = plan
  variables {
    capacity_provider = "EXTERNAL"
  }
  expect_failures = [var.capacity_provider]
}


run "invalid_negative_min_size" {
  command = plan
  variables {
    min_size = -1
  }
  expect_failures = [var.min_size]
}

run "invalid_zero_max_size" {
  command = plan
  variables {
    max_size = 0
  }
  expect_failures = [var.max_size]
}

run "invalid_empty_tag_key" {
  command = plan
  variables {
    tags = { "" = "invalid" }
  }
  expect_failures = [var.tags]
}
