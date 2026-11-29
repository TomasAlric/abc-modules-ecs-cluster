# abc-modules-ecs-cluster

Módulo Terraform fictício para provisionamento e governança de clusters Amazon ECS baseados em `terraform_data` (provider `terraform.io/builtin/terraform`).

## Histórico de Versões Manuais

- `v6.2.0`: Evolução das opções de arquitetura (`x86_64`, `arm64`, alias `amd64`) e capacidade.
- `v6.1.1`: Correção de configuração de capacidade mínima e máxima.
- `v6.1.0`: Suporte aos provedores de capacidade `FARGATE` e `FARGATE_SPOT`.
- `v6.0.0`: Implementação inicial do módulo ECS.


## Upgrade de Consumidores

Para atualizar consumidores existentes mantendo a mesma linhagem de state:

1. Altere o parametro `?ref=` no bloco `module "ecs_cluster"` para a nova tag estavel certificada.
2. Execute `terraform init -upgrade` e revise o `terraform plan` garantindo ausencia de `replace` nos recursos criticos.
3. Aplique o plano (`terraform apply`) e valide idempotencia pos-upgrade (`terraform plan -detailed-exitcode`).
