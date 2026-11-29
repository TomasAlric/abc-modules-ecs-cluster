# Changelog

## [6.3.1](https://github.com/TomasAlric/abc-modules-ecs-cluster/compare/v6.3.0...v6.3.1) (2026-11-29)


### Correções

* correct minimum capacity validation ([#14](https://github.com/TomasAlric/abc-modules-ecs-cluster/issues/14)) ([2634443](https://github.com/TomasAlric/abc-modules-ecs-cluster/commit/2634443524c24791e3e5d47047d917067de460b6))

## [6.3.0](https://github.com/TomasAlric/abc-modules-ecs-cluster/compare/v6.2.1...v6.3.0) (2026-11-29)


### Correções

* correct capacity provider configuration ([#10](https://github.com/TomasAlric/abc-modules-ecs-cluster/issues/10)) ([2937a5e](https://github.com/TomasAlric/abc-modules-ecs-cluster/commit/2937a5ed3d30b2697b7b74be0a60d4d73a5d98bc))
* correct metadata normalization ([#12](https://github.com/TomasAlric/abc-modules-ecs-cluster/issues/12)) ([e80355a](https://github.com/TomasAlric/abc-modules-ecs-cluster/commit/e80355a25adc99634e5f65d1855398c1e33decea))


### Funcionalidades

* add configurable maintenance window ([#11](https://github.com/TomasAlric/abc-modules-ecs-cluster/issues/11)) ([65cf32d](https://github.com/TomasAlric/abc-modules-ecs-cluster/commit/65cf32dc21790f16a023fcfdf5f31845f2aa39c2))

## [6.2.1](https://github.com/TomasAlric/abc-modules-ecs-cluster/compare/v6.2.0...v6.2.1) (2026-11-29)


### Correções

* correct ECS capacity validation ([#8](https://github.com/TomasAlric/abc-modules-ecs-cluster/issues/8)) ([7ba3480](https://github.com/TomasAlric/abc-modules-ecs-cluster/commit/7ba3480cb69c50a9ac226f90e6fe96346b859aef))

## 6.2.0 (2026-11-25)

* Evolução das opções de arquitetura (`x86_64`, `arm64` e normalização `amd64`) e configuração de capacidade para container instances ECS.

## 6.1.1 (2026-11-20)

* Corrige validação de limites inteiros de capacidade (`min_size`, `desired_capacity`, `max_size`) e chaves de tags.

## 6.1.0 (2026-11-15)

* Adiciona suporte aos capacity providers `FARGATE` e `FARGATE_SPOT`.

## 6.0.0 (2026-11-10)

* Implementação inicial do módulo ECS fictício com recursos `ecs_cluster`, `capacity_provider`, `node_group` e `cluster_metadata`.
