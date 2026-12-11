# 0001. A entrevista visual é uma capacidade de runtime neutra

## Status
Accepted

## Context
As skills do groundwork são prosa pura e não citam ferramenta nem variável de ambiente de
nenhum runtime. Só três coisas dependem do host hoje, todas descritas em
`skills/_runtime/RUNTIMES.md`, cada uma com um caminho degradado que é mais lento mas nunca
errado. Os testes estruturais (`tests/run.sh`, grupo "Host neutrality") garantem isso.

A entrevista visual precisa de algo que a conversa do terminal não dá: uma página no
navegador e um caminho de volta para as respostas. Duas formas de entregar isso foram
consideradas:

- **Qualquer runtime.** A capacidade é descrita em termos neutros, e o lado do agente se
  resume a rodar um comando de shell e ler a resposta.
- **Claude Code primeiro.** Usar o que só o Claude Code oferece, como um comando em segundo
  plano que acorda o agente ao terminar, e morar fora de `skills/`, como `agents/`. Codex e os
  demais runtimes continuariam no terminal, e o groundwork ganharia seu primeiro
  comportamento não portável.

## Decision
A entrevista visual é a quarta capacidade de `skills/_runtime/RUNTIMES.md`, com "perguntar na
conversa" como caminho degradado. O que a implementa mora dentro de `skills/` e não depende
de nenhum runtime específico.

## Consequences
- Qualquer runtime que rode um comando de shell ganha a entrevista visual, e o que não
  consegue continua exatamente como hoje.
- Atalhos de um harness específico ficam proibidos, mesmo quando simplificariam a espera pela
  resposta.
- O README deixa de dizer que três coisas dependem do host: passam a ser quatro.
- Os testes de neutralidade passam a valer para o que a feature entregar.
- A linguagem do servidor vira uma decisão própria: precisa ser algo que todo usuário do
  groundwork já tenha.
