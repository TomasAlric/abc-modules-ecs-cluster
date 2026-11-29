# Arquitetura do laboratório

```mermaid
flowchart TD
  I[Issue RUN ou BUILD] --> P[Feature PR]
  P --> V[Preview da biblioteca Release Please]
  V --> C[Referência candidata Git]
  C --> T[Terraform Test e Day 0]
  C --> U[Consumidor externo e Day 2]
  T --> G[Terraform certification]
  U --> G
  G --> M[Squash protegido]
  M --> R[Release PR acumulativo]
  R --> F[Certificação completa da árvore combinada]
  F --> A[Decisão humana e merge protegido]
  A --> W[Autorização somente leitura e writer no Environment release]
  W --> S[Tag anotada, release e certificado]
  S --> V
```

A definição confiável da base prepara a ref sem executar o candidato. O CI executa código candidato sem PAT. O writer aceita uma única proposta com repo, versão, árvore, merge, tentativa e digest. O token fine-grained tem escopo do produto e reside no Environment release, limitado à main. O consumidor usa terraform_data e o provider embutido. Na aplicação corporativa os testes de infraestrutura existentes fornecem os resultados de instalação, upgrade e limpeza.
