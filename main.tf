locals {
  canonical_architecture = var.architecture == "amd64" ? "x86_64" : var.architecture

  cluster = {
    name                 = var.cluster_name
    capacity_provider    = upper(trimspace(var.capacity_provider))
    bottlerocket_version = var.bottlerocket_version
    architecture         = local.canonical_architecture
    desired_capacity     = var.desired_capacity
    min_size             = var.min_size
    max_size             = var.max_size
    container_insights   = var.container_insights
    tags                 = { for k, v in var.tags : trimspace(k) => trimspace(v) }
  }

  capacity_config = {
    cluster_name      = var.cluster_name
    capacity_provider = upper(trimspace(var.capacity_provider))
    desired_capacity  = var.desired_capacity
    min_size          = var.min_size
    max_size          = var.max_size
  }

  node_config = {
    cluster_name         = var.cluster_name
    bottlerocket_version = var.bottlerocket_version
    architecture         = local.canonical_architecture
    maintenance_window   = var.maintenance_window
  }
}

resource "terraform_data" "ecs_cluster" {
  input = local.cluster
}

resource "terraform_data" "capacity_provider" {
  input = local.capacity_config
}

resource "terraform_data" "node_group" {
  input = local.node_config
}

resource "terraform_data" "cluster_metadata" {
  input = {
    cluster_name       = var.cluster_name
    container_insights = var.container_insights
    tags               = { for k, v in var.tags : trimspace(k) => trimspace(v) }
  }
}
