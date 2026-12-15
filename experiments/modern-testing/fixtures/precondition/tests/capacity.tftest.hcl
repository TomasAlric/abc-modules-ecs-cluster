run "accept_boundary" {
  command = plan

  variables {
    desired_capacity = 4
  }

  assert {
    condition     = terraform_data.capacity.input == 4
    error_message = "Desired capacity at the upper bound must be accepted."
  }
}

run "reject_below_minimum" {
  command = plan

  variables {
    desired_capacity = 0
  }

  expect_failures = [terraform_data.capacity]
}

run "reject_above_maximum" {
  command = plan

  variables {
    desired_capacity = 5
  }

  expect_failures = [terraform_data.capacity]
}
