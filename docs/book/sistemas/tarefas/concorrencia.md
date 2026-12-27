# Concorrência e isolamento com pulsar

[Índice geral](../../README.md) › [Concorrência e execução](../README.md) › [Tarefas e isolamento](README.md)

**Capítulo 34 de 35** · [Índice alfabético](../../indice.md)

**● 34 · Concorrência e isolamento com pulsar**

Uma venda acabou de deixar três lugares livres. Você quer emitir um aviso com o saldo daquele instante, mesmo que a próxima venda aconteça antes da impressão. Qual estado a tarefa precisa receber?

```moi
package tickets

import moilang.library.io.Console

pulsar func publish(values: int[]) {
    Console.printline(values[0])
}

func main(): int {
    var seats = [3]
    publish(seats)
    seats[0] = 1
    return 0
}
```

**Saída esperada**

```text
3
```

A declaração `pulsar func` define uma tarefa. Na máquina virtual testada, esse argumento é isolado na chamada. A tarefa recebe o conteúdo com 3. Atualizar o array do chamador para 1 depois do envio não atualiza o aviso.

## Isole a hipótese que está testando

Uma impressão de 3, sozinha, também seria compatível com uma tarefa que lesse o array original muito cedo. Examine o [teste com tarefas aninhadas](../../../../bootstrap/fixtures/Pulsar.moi) e tente o [caso de captura genérica](../../../../bootstrap/fixtures/InvalidPulsarCapture.moi). Nesse último, o compilador emite `MOISL5003` ao não conseguir provar o isolamento da captura. Reduza o dado enviado a um valor concreto, como o saldo inteiro.

## Duas confirmações para a última cadeira

Imagine duas tarefas que recebem uma cópia do saldo 1 e aprovam um ingresso cada. Nenhuma delas precisou modificar a memória da outra. Ainda assim houve duas aprovações. Centralize a decisão e a atualização do saldo em uma única sequência de operações. Distribua a emissão dos avisos depois da confirmação.

O exemplo não pressupõe ordem entre tarefas distintas, paralelismo físico ou suporte em todos os alvos.

## Laboratório · Enumerar as intercalações

Modele cada venda como dois passos. Em **L**, um atendente lê o saldo e guarda uma decisão local. Em **C**, confirma se a leitura permitiu e grava o saldo calculado a partir dela, sem verificar se algo mudou. Cada atendente precisa ler antes de confirmar. Com dois atendentes, A e B, sobram seis ordens possíveis. Comece com um lugar e dois pedidos de um.

| Ordem dos passos | Confirmações | Saldo final |
| --- | ---: | ---: |
| LA CA LB CB | 1 | 0 |
| LA LB CA CB | 2 | 0 |
| LA LB CB CA | 2 | 0 |
| LB CB LA CA | 1 | 0 |
| LB LA CB CA | 2 | 0 |
| LB LA CA CB | 2 | 0 |

O saldo final parece correto em todas as linhas. A propriedade que revela o erro é `confirmações + saldo == 1`. Quatro das seis ordens a violam. Isso não estima a probabilidade de falha, pois não conhecemos a distribuição das ordens em execução.

Refaça a tabela exigindo que a confirmação confira a versão lida e atualize saldo e versão em uma única operação indivisível. Após a primeira venda, uma decisão baseada na versão antiga precisa ser descartada. Esse modelo explora todas as ordens para dois participantes e dois passos por participante. Ele não simula o escalonador da VM.

## Confira o que aprendeu

Como detectar um aviso antigo que chega atrasado?

<details>
<summary>Ver resposta</summary>

Inclua na mensagem o identificador da sessão e um número crescente atribuído na confirmação. O consumidor pode comparar a versão recebida à última exibida para aquela sessão.

</details>

---

← [33 · Importar um contrato MON como tipo](../../serializacao/mon/contratos.md) · [Índice da pasta](README.md) · [35 · Projeto final · Da Moi ao WebAssembly](../webassembly/wasm.md) →
