# 0001. Entrevista visual

## Problema

As entrevistas do groundwork acontecem hoje dentro da conversa do terminal. Para quem
responde, isso cansa:

- A leitura é difícil. Letra pequena e texto corrido de terminal são bem menos agradáveis
  do que uma página com tipografia confortável.
- Não dá para enxergar o todo. O histórico de perguntas e decisões só existe rolando o
  terminal para cima.
- As respostas são limitadas. Falta espaço para anotar, escrever texto livre maior ou
  marcar várias coisas de uma vez.
- As opções aparecem como rótulos curtos, não como a coisa em si.

## Usuários

Quem conduz a especificação de uma feature com o groundwork e responde às entrevistas, em
qualquer runtime que carregue as skills (Claude Code, Codex e os demais).

## Objetivos

Em ordem de prioridade:

1. **Legibilidade.** Ler as perguntas e o contexto delas numa página do navegador, com
   tipografia confortável, em vez de ler no terminal.
2. **Enxergar o todo.** O histórico de perguntas e decisões da entrevista fica visível na
   mesma página, rolando.
3. **Respostas ricas.** Anotar, escrever texto livre maior e marcar várias coisas de uma vez.
4. **Ver as opções de verdade.** Secundário em relação aos três acima.

Em todos os casos, o agente recebe as respostas sem que a pessoa precise copiar nada de
volta para o terminal.

## Não-objetivos

- **O HTML não é um artefato.** A página é efêmera e não fica gravada no repositório. Todo o
  registro continua em Markdown, como hoje: `prd.md`, ADRs e glossário.

## Critérios de aceitação

Em construção: o `survey` acrescenta critérios à medida que as decisões se resolvem.

- Nada do que a feature entrega dentro de `skills/` cita ferramenta, variável de ambiente ou
  sintaxe de um runtime específico. O lado do agente se resume a rodar um comando de shell e
  ler a resposta. (ADR 0001)
- `skills/_runtime/RUNTIMES.md` descreve a entrevista visual como a quarta capacidade: o que o
  groundwork precisa, como satisfazer e o caminho degradado. (ADR 0001)
- Num runtime que não oferece a capacidade, a entrevista acontece na conversa, como hoje.
  (ADR 0001)

## Fora de escopo

A definir.
