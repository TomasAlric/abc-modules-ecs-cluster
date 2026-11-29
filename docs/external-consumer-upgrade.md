# Upgrade entre repositórios

A fixture pertence à branch poc/brownfield-external-consumer da POC 01. O Day 2 verifica seu SHA antes da execução. A fonte do módulo é git::https://github.com/TomasAlric/abc-modules-ecs-cluster.git?ref=TAG. A instalação registra commit e árvore efetivamente baixados. O upgrade reutiliza o diretório e state, verifica lineage e IDs críticos, analisa o plano antes do apply, exige plano posterior sem mudança e verifica state vazio no destroy.

Os arquivos stable-*.json contêm os resultados locais contra tags públicas; os certificados nas releases apontam para o CI hospedado dos candidatos. Uma tentativa de inicializar um candidato inexistente revelou falha no cleanup da fixture original. A correção recupera a configuração de origem, inicializa e destrói os recursos sintéticos. Os dois resultados foram preservados. Nenhum state bruto é publicado.
