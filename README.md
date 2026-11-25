# abc-modules-ecs-cluster

Módulo Terraform fictício para provisionamento e governança de clusters Amazon ECS baseados em `terraform_data` (provider `terraform.io/builtin/terraform`).

## Histórico de Versões Manuais

- `v6.2.0`: Evolução das opções de arquitetura (`x86_64`, `arm64`, alias `amd64`) e capacidade.
- `v6.1.1`: Correção de configuração de capacidade mínima e máxima.
- `v6.1.0`: Suporte aos provedores de capacidade `FARGATE` e `FARGATE_SPOT`.
- `v6.0.0`: Implementação inicial do módulo ECS.
