# Comitê de release simulado

Produto abc-modules-ecs-cluster. Estável v6.2.1. Proposta v6.3.0.

| Issue | PR | Responsabilidade | Individual | Decisão do laboratório |
|---|---|---|---|---|
| [#3](https://github.com/TomasAlric/abc-modules-ecs-cluster/issues/3) | [#11](https://github.com/TomasAlric/abc-modules-ecs-cluster/pull/11) | BUILD | MINOR | Integrado primeiro |
| [#2](https://github.com/TomasAlric/abc-modules-ecs-cluster/issues/2) | [#10](https://github.com/TomasAlric/abc-modules-ecs-cluster/pull/10) | RUN | PATCH | Sincronizado e integrado |
| [#4](https://github.com/TomasAlric/abc-modules-ecs-cluster/issues/4) | [#12](https://github.com/TomasAlric/abc-modules-ecs-cluster/pull/12) | RUN | PATCH | Sincronizado e integrado |
| [#5](https://github.com/TomasAlric/abc-modules-ecs-cluster/issues/5) | [#13](https://github.com/TomasAlric/abc-modules-ecs-cluster/pull/13) | BUILD | NONE | Documentação integrada à árvore |
| [#6](https://github.com/TomasAlric/abc-modules-ecs-cluster/issues/6) | [#14](https://github.com/TomasAlric/abc-modules-ecs-cluster/pull/14) | RUN | PATCH | Pendente e fora da proposta |

A pauta propôs 6.3.0 para o conjunto. A, B e C tinham certificação individual verde na integração; D passou pelo CI sem incremento próprio. E ficou pendente de sincronização e nova certificação.

O [Release PR #15](https://github.com/TomasAlric/abc-modules-ecs-cluster/pull/15) recebeu PASS no [run 46318878942](https://github.com/TomasAlric/abc-modules-ecs-cluster/actions/runs/46318878942). A decisão explícita de merge ocorreu após o gate, em simulação autorizada pelo Owner. Nenhum revisor independente foi simulado.
