# Certificação de PRs concorrentes

O preview usa a biblioteca fixada para calcular o efeito individual, o pendente na main e a combinação. PRs elegíveis recebem RC SemVer. Os restantes podem usar candidate/pr-N/sha. A atualização do comentário é informativa. Após avanço da main, sincronize a branch e aguarde uma nova execução sobre a base correta. Nunca mova a referência anterior.

O #15 reuniu os PRs #11, #10 e #12, nessa ordem, além da documentação #13. O #14 continuou aberto. O #16 corrigiu o caso em que o payload de synchronize ainda trazia uma base anterior ao primeiro pai do merge sintético. O produtor e o CI conferem o checkout confiável e os pais. O gate final compara árvore e metadados. A corrida S9 entre edição de título/corpo e registro do novo check continua relevante para a aprovação do Feature PR.

Na fixture de interação, elevar desired_capacity a 3 com teto 4 passou; reduzir o teto a 2 com desired_capacity 2 passou. A combinação 3/2 falhou no Terraform Test. Os logs separados acompanham o relatório. Cada certificação começa com state próprio; Day 2 conserva o state apenas entre origem e destino daquela execução.
