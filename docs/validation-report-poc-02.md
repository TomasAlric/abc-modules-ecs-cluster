# POC 02 · Brownfield e certificação de múltiplos PRs

## Resultado

**PASS no laboratório, H46–H60.**

O módulo público fictício usa apenas terraform_data. A adoção preservou quatro entregas manuais. Uma única release MINOR reuniu os três PRs funcionais elegíveis. O consumidor externo instalou os módulos a partir das refs públicas. O laboratório simulou RUN, BUILD e o comitê com uma conta. A aprovação independente e os custos de clusters corporativos permanecem fora deste ensaio.

| ID | Resultado | Observação e evidência |
|---|---|---|
| H46 | PASS | A árvore de v6.0.0 contém o módulo legado, anterior à automação. |
| H47 | PASS | Releases manuais v6.0.0, v6.1.0, v6.1.1 e v6.2.0 têm commits distintos. [Inventário com SHA, tree, notas e IDs](evidence/manual-baseline-inventory.json) |
| H48 | PASS | Configuração em c39b885 após v6.2.0, inventário integrado por #7. A primeira proposta elegível seguiu a correção #8. |
| H49 | PASS | Releitura via API e Git das quatro tags, árvores, blobs do changelog, IDs de release, notas e assets coincidiu com o inventário da adoção. |
| H50 | PASS | Certificados contêm SHA do consumidor, SHA/tree baixados, origem e destino, identidade preservada, idempotência e cleanup. [Certificado de 6.3.0](evidence/cert-630.json) |
| H51 | PASS | Cinco issues e PRs coexistiram, com branches distintas. [Comitê](release-committee.md) |
| H52 | PASS | Inicialmente os fixes projetaram 6.2.2, a feature 6.3.0 e docs sem incremento próprio. Os comentários exibem o impacto individual e o acumulado. [PRs e comentários](evidence/pull-requests.json) |
| H53 | PASS | Após #11, A e C receberam RCs de 6.3.0. O PR #14 manteve incremento individual PATCH e passou a projetar MINOR no conjunto. [Comentário antes da publicação](evidence/pr-e-before.json) |
| H54 | PASS | No run 46319011634 o writer recalculou #14 para 6.3.1 sobre 6.3.0. O comentário manteve ID 7263468829. [Após a publicação](evidence/pr-e-after.json) |
| H55 | PASS | O Release PR #15 permaneceu o mesmo entre a feature e as duas correções. CI 46318878942 certificou sua revisão final. |
| H56 | PASS | #15 executou certificação completa. No #18 os dois testes individuais passaram e o combinado falhou, mesmo com Day 0 e Day 2 verdes. GitHub reportou BLOCKED; PR fechado sem merge. [CI negativo](https://github.com/TomasAlric/abc-modules-ecs-cluster/actions/runs/46319328620) |
| H57 | PASS | #15 publicou v6.3.0; nenhuma estável 6.2.2. O changelog identifica #10, #11 e #12. #13 alterou a árvore documental. [Auditoria](evidence/audit-630.json) |
| H58 | PASS | No commit 9d6ef05 de v6.3.0 a validação de min_size ainda não possui o teto 1000 do PR #14. Esse PR permanecia aberto quando o comentário foi recalculado. |
| H59 | PASS | Após sincronização e CI 46319185110, #14 entrou em main sem features pendentes. O Release PR #19 executou CI 46319329951 e foi integrado explicitamente. [Auditoria do PATCH](evidence/audit-631.json) |
| H60 | PASS | Secret somente em Environment release, política de branch main, can_admins_bypass=false, sem revisores nem temporizador. O job sentinela do run 46318818233 foi recusado pela proteção antes da execução. [Negativa hospedada](https://github.com/TomasAlric/abc-modules-ecs-cluster/actions/runs/46318818233) |

**Complemento da POC 01.** H35 e H39 receberam evidência hospedada de adoção e primeira publicação em um módulo legado independente. H43 foi exercitado na entrega legítima v6.3.1 em dois pontos de interrupção. O inventário registrou a mesma ref e commit, release ausente no primeiro ponto e asset ausente no segundo. A recuperação preservou o ID da release e o auditor verificou o digest anotado contra a proposta. Tag Git, GitHub Release e upload do certificado são etapas distintas. Um consumidor pode resolver a tag durante a interrupção. [Recuperação](evidence/hosted-recovery.json)

**S9.** Os eventos reais de #10 incluem fix → feat → feat! → fix no mesmo PR. O replay do verificador sobre a certificação hospedada rejeitou edição de título, footer breaking, revisão/tentativa incorreta, metadados obsoletos, reuso e política divergente. O comentário serve ao comitê. A janela entre edição e agendamento do check no mesmo SHA continua existindo. [Timeline](evidence/metadata-edits.json) · [16 recusas locais](evidence/authorization-replay.txt)

## Negativos, falhas e correções

- As fixtures da biblioteca verificam manifest incompatível e tag ausente. Durante a interrupção real de 6.3.1 o resolvedor recusou o manifest adiantado. [Baseline em publicação](evidence/partial-baseline.txt)
- Colisão de RC em remoto local foi recusada mantendo o SHA original. Um plano Terraform com substituição explícita do cluster crítico foi rejeitado antes do apply. O destroy do experimento terminou com zero recursos. [Colisão](evidence/rc-collision.txt) · [Análise](evidence/replacement.json)
- Um destino inexistente reprovou o upgrade externo e revelou uma falha real no cleanup. O consumidor corrigido recupera a configuração de origem e distingue verificações ainda não executadas. [Antes](evidence/absent-candidate.json) · [Reteste](evidence/absent-retest.json)
- O primeiro produtor do #15 recusou pais divergentes em 46318001141. Reabrir o PR não corrigiu a base do payload. #16 validou o pai da revisão sintética contra a main efetivamente obtida; o novo candidato foi certificado integralmente.
- O capítulo de recuperação usa paradas posteriores à autorização. Os experimentos não concedem permissão para publicar candidato reprovado. A visibilidade de prévias durante indisponibilidade depende da entrega de eventos e do acesso à API. A reconciliação pode ser repetida após recuperação.

## Fontes, escopo e reprodução

O repositório público permitiu repetir Actions, proteção de branch e Environment da POC 01. O laboratório reaproveitou o clone iniciado pelo Argon. O repo original manteve main 7ce5268ee31e7156ed5aa711074c6020aff2bbd8 e o inventário de tags e releases. Somente a branch consumidora avançou. Os certificados de 6.2.1 e 6.3.0 registram ebb4d817d76ebc92bb1caf6d3a3b868d53c94129; o de 6.3.1 usa afd4d182d36f1bef06d1fce4e5c4d56fdf4035f5.

Use Terraform 1.6.6 e execute scripts/certify.sh na árvore candidata. Para auditar uma versão automatizada, execute python3 scripts/audit-release.py TAG PR RUN. A suíte do consumidor recebe tag de origem, destino, árvore esperada e caminho JSON em um checkout do consumidor no SHA certificado. As suítes hospedadas testam RCs. Os resultados stable-*.json registram upgrades locais posteriores contra as tags oficiais na rede.

[Métricas até o fechamento experimental](evidence/metrics.json) · [Durações por run, em segundos de calendário](evidence/runs.json) · [PRs e SHAs](evidence/pull-requests.json). Nenhuma cobrança de Actions foi consultada. Recursos AWS utilizados: zero. O modelo de custos e a eficácia de revisão por vários engenheiros exigem dados do piloto corporativo.


## Medidas e limites da observação

O inventário até #19 contém 13 PRs, quatro releases manuais, três estáveis automatizadas e 26 referências candidatas, incluindo 23 pre-releases SemVer. O módulo final tem 18 runs de contrato Terraform. O replay da autorização cobriu 16 recusas. O CI da release acumulativa levou 70 segundos de calendário; o tempo inclui espera de runner. Quatro previsões em aberto precisaram de atualização após a integração de B. O workflow registrou A, C, D e E. A publicação posterior mudou novamente a previsão de E. A contagem mede esses eventos observados e não estima o custo de uma equipe corporativa. [Atualizações após B](evidence/refresh-after-feature.txt)

A anotação de v6.3.1 aponta para afb280745bc423bc07b5032e0f936b983d430fe3. A árvore certificada é ec96ef65b0d5f41c5ba9ee1ab1dd69c8f4ad41a3. O digest da proposta conferido pelo auditor é 5c584e0fdab417708072912999c90877687440febad1b3adb7a945dc458ecdd2. A repetição da publicação concluída terminou com sucesso, preservando o ID 462724604 da release e o ID 810177261 do asset, no run [46321100070](https://github.com/TomasAlric/abc-modules-ecs-cluster/actions/runs/46321100070). A remoção das paradas experimentais ocorre por PR de manutenção, após o ensaio.

Para o piloto corporativo, manter a aprovação humana do Release PR, revisão de CODEOWNERS e proteção de tags. Vincular os workflows de infraestrutura existentes ao mesmo contrato de repo, versão de origem, árvore, execução e resultado de cleanup. A POC não mediu gasto financeiro, tempo de comitê real ou capacidade de detectar incompatibilidades de runtime em ECS na AWS.
