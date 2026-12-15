# Containers Products · integração do módulo de referência

Em 15/12/2026 o módulo passou a consumir o renderer central em um exemplo de leitura isolado. A apresentação ativa, os scripts de certificação, a versão mínima `>= 1.6.6, < 2.0.0`, os 18 contratos originais e os workflows de publicação permanecem iguais. [Relatório integrado, critérios e evidência do adapter](https://github.com/TomasAlric/terraform-module-release-please-poc/blob/poc/certification-evolution/docs/certification-evolution.md) · [Decisões e piloto](https://github.com/TomasAlric/terraform-module-release-please-poc/blob/poc/certification-evolution/docs/adoption-v2.md).

## O que verificar

| Item | Resultado |
| --- | --- |
| Base | `main` em `7e2c444168a12fe3a18e28c1f24d67f2723828af`, árvore `57df42f6b4857e960d8caaa03bf828e85af39dca`, estável v6.3.1 |
| Origem da branch `poc/certification-evolution` | `poc/terraform-modern-testing` em `f6ddc288ab53a1162a9e694e0e009bdfc3781695`, árvore `199ec6348f2c0255134b568181f61136fc564d91` |
| Prova anterior | [Relatório](modern-terraform-testing.md) e [run 49534859452](https://github.com/TomasAlric/abc-modules-ecs-cluster/actions/runs/49534859452). Benchmark e mocks permanecem válidos no escopo registrado. |
| Integração | [Run 49539056823](https://github.com/TomasAlric/abc-modules-ecs-cluster/actions/runs/49539056823), revisão `507fb2949220195de9eadfd6ddb661e3656fb42c`, árvore `0c7fd5a0859cdbb42c7505fc2f90c23277a24b79`. PASS local e hospedado para 18/18 contratos em 1.6.6 e 1.17.3, suíte de release e 3/3 testes da adaptação |
| Reutilização | [Exemplo e reprodução](../experiments/certification-preview/GUIDE.md). O [workflow](../.github/workflows/certification-evolution.yml) lê o kit em `0d4c69d9aaec081b8e180a660f97ca4b60569f4c`, sem copiar o renderer. |
| Evolução real de código | No [replay do framework](https://github.com/TomasAlric/terraform-module-release-please-poc/actions/runs/49539449143), a troca exclusiva do SHA de v6.2.1 para `65cf32d` mudou um grupo de nós sintético, preservou cinco IDs e deixou o inventário vazio. |

**EVALUATE** para uso do comentário no módulo. O adapter mapeia campos da previsão v3. Uma base vencida oculta a previsão. Sucesso legado não concede aprovação v4. O writer atualmente instalado interpreta campos do corpo antigo para validar identidade. A ativação depende da integração com evidência autenticada, invalidação e revisão da central. [Comentário real do kit, sem certificação](https://github.com/TomasAlric/terraform-module-release-please-poc/pull/44#issuecomment-7734889327).

**KEEP LEGACY** para `scripts/certify/run-day0.sh`, `run-day2.sh`, análise de plano, state, recuperação e publicação. A matriz do laboratório usa recursos locais e não representa a infraestrutura em execução. Os guias de [testes modernos](../experiments/modern-testing/GUIDE.md) e [preview](../experiments/certification-preview/GUIDE.md) usam `GUIDE.md` para ficar fora da descoberta de arquivos de release do Release Please.
