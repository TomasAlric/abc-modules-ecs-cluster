# Changelog

## 6.2.0 (2026-11-25)

* Evolução das opções de arquitetura (`x86_64`, `arm64` e normalização `amd64`) e configuração de capacidade para container instances ECS.

## 6.1.1 (2026-11-20)

* Corrige validação de limites inteiros de capacidade (`min_size`, `desired_capacity`, `max_size`) e chaves de tags.

## 6.1.0 (2026-11-15)

* Adiciona suporte aos capacity providers `FARGATE` e `FARGATE_SPOT`.

## 6.0.0 (2026-11-10)

* Implementação inicial do módulo ECS fictício com recursos `ecs_cluster`, `capacity_provider`, `node_group` e `cluster_metadata`.
