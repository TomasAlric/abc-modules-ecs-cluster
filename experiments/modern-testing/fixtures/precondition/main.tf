terraform {
  required_version = ">= 1.6.6, < 2.0.0"
}

variable "min_size" {
  type    = number
  default = 1
}

variable "desired_capacity" {
  type    = number
  default = 2
}

variable "max_size" {
  type    = number
  default = 4
}

resource "terraform_data" "capacity" {
  input = var.desired_capacity

  lifecycle {
    precondition {
      condition     = var.min_size <= var.desired_capacity && var.desired_capacity <= var.max_size
      error_message = "Desired capacity must be between min_size and max_size."
    }
  }
}
