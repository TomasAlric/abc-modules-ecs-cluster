output "cluster" {
  description = "Contrato publico de configuracao do cluster ECS ficticio."
  value       = terraform_data.ecs_cluster.input
}

output "capacity_config" {
  description = "Configuracao efetiva de capacidade do cluster ECS."
  value       = terraform_data.capacity_provider.input
}

output "node_config" {
  description = "Configuracao efetiva de nodes Bottlerocket do cluster ECS."
  value       = terraform_data.node_group.input
}

output "critical_ids" {
  description = "Identificadores persistentes dos recursos criticos do modulo."
  value = {
    cluster_id           = terraform_data.ecs_cluster.id
    capacity_provider_id = terraform_data.capacity_provider.id
  }
}
