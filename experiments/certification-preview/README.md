# Preview do ECS com o renderer central

Exemplo isolado de apresentação. A partir da raiz do módulo, aponte `KIT_ROOT` para o diretório `kit` de um checkout confiável do framework com `release/compact-comment.cjs`.

```sh
KIT_ROOT=/caminho/para/framework/kit node --test experiments/certification-preview/preview.test.cjs
```

`renderPreview(preview, status)` recebe o JSON v3 produzido por [preview.cjs](../../scripts/release/preview.cjs) e o estado informado pelo chamador. As versões e incrementos vêm do Release Please. Os testes usam dados simulados e rodam sem credenciais. Uma base desatualizada ou invalidação explícita remove a previsão e o candidato. Fora de pendência e invalidação, o resultado fica sem confirmação, inclusive quando o CI legado informa sucesso.

O exemplo só devolve Markdown. O [writer atual](../../scripts/release/comment.cjs) lê campos do texto antigo para validar identidade e atualizar comentários. Preservá-lo até integrar a validação completa da proposta, tentativa e evidência v4 no fluxo central. Trocar apenas o Markdown quebraria essa verificação.
