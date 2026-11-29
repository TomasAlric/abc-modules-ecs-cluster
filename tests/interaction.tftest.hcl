run "change_a" {
  command = plan
  variables {
    cluster_name     = "interaction"
    desired_capacity = 3
    max_size         = 4
  }
  assert {
    condition     = var.desired_capacity <= var.max_size
    error_message = "Desired capacity exceeds the consumer ceiling"
  }
}

run "change_b" {
  command = plan
  variables {
    cluster_name     = "interaction"
    desired_capacity = 2
    max_size         = 2
  }
  assert {
    condition     = var.desired_capacity <= var.max_size
    error_message = "Desired capacity exceeds the consumer ceiling"
  }
}

run "combined" {
  command = plan
  variables {
    cluster_name     = "interaction"
    desired_capacity = 3
    max_size         = 2
  }
  assert {
    condition     = var.desired_capacity <= var.max_size
    error_message = "Desired capacity exceeds the consumer ceiling"
  }
}
