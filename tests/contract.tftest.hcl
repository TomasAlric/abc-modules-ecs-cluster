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

run "normalized_capacity_provider" {
  command = plan
  variables {
    capacity_provider = " fargate "
  }
  assert {
    condition     = output.cluster.capacity_provider == "FARGATE" && output.capacity_config.capacity_provider == "FARGATE"
    error_message = "capacity_provider deve ser normalizado com trimspace e upper."
  }
}


run "invalid_negative_min_size" {
  command = plan
  variables {
    min_size = -1
  }
  expect_failures = [var.min_size]
}

run "invalid_excessive_min_size" {
  command = plan
  variables {
    min_size = 1001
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

run "normalized_metadata_tags" {
  command = plan
  variables {
    tags = { " environment " = " production " }
  }
  assert {
    condition     = output.cluster.tags["environment"] == "production"
    error_message = "As tags de metadados devem remover espacos excedentes nas chaves e valores."
  }
}


run "arm64_architecture" {
  command = plan
  variables {
    architecture     = "arm64"
    desired_capacity = 3
    min_size         = 1
    max_size         = 6
  }
  assert {
    condition     = output.cluster.architecture == "arm64" && output.node_config.architecture == "arm64" && output.capacity_config.desired_capacity == 3 && output.capacity_config.max_size == 6
    error_message = "Deve suportar arquitetura arm64 e opcoes de capacidade."
  }
}

run "amd64_alias_normalization" {
  command = plan
  variables {
    architecture = "amd64"
  }
  assert {
    condition     = output.cluster.architecture == "x86_64" && output.node_config.architecture == "x86_64"
    error_message = "O alias amd64 deve ser normalizado para x86_64."
  }
}

run "invalid_architecture" {
  command = plan
  variables {
    architecture = "ppc64le"
  }
  expect_failures = [var.architecture]
}

run "custom_maintenance_window" {
  command = plan
  variables {
    maintenance_window = "Thu:02:00-Thu:03:00"
  }
  expect_failures = [var.maintenance_window]
}

run "valid_maintenance_window" {
  command = plan
  variables {
    maintenance_window = "thu:02:00-thu:03:00"
  }
  assert {
    condition     = output.node_config.maintenance_window == "thu:02:00-thu:03:00"
    error_message = "Deve propagar maintenance_window configuravel no node_config."
  }
}

run "custom_apply_critical_ids" {
  command = apply
  variables {
    cluster_name         = "ecs-custom-apply"
    capacity_provider    = "EC2"
    bottlerocket_version = "1.25.0"
    architecture         = "arm64"
    desired_capacity     = 2
    min_size             = 1
    max_size             = 5
    container_insights   = true
    tags                 = { environment = "test", team = "containers" }
  }
  assert {
    condition     = output.cluster.name == "ecs-custom-apply" && output.cluster.architecture == "arm64" && output.critical_ids.cluster_id != "" && output.critical_ids.capacity_provider_id != ""
    error_message = "Os recursos criticos devem emitir IDs persistentes."
  }
}


run "invalid_trailing_hyphen" {
  command = plan
  variables {
    cluster_name = "ecs-poc-"
  }
  expect_failures = [var.cluster_name]
}
