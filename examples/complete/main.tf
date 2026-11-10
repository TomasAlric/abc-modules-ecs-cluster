module "ecs_cluster" {
  source = "../.."

  cluster_name         = "ecs-complete-example"
  capacity_provider    = "EC2"
  bottlerocket_version = "1.24.0"
  architecture         = "x86_64"
  desired_capacity     = 2
  min_size             = 1
  max_size             = 4
  container_insights   = true
  tags = {
    environment = "lab"
    service     = "containers"
  }
}

output "cluster" {
  value = module.ecs_cluster.cluster
}
