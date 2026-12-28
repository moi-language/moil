# Reconstituir o saldo por recursão

[Índice geral](../../README.md) › [Dados e algoritmos](../README.md) › [Recursão e pilha](README.md)

**Capítulo 14 de 35** · [Índice alfabético](../../indice.md)

**● 14 · Reconstituir o saldo por recursão**

O auditor quer saber o saldo **depois dos primeiros n pedidos**. Se você já soubesse o saldo depois de n − 1 pedidos, quanto trabalho faltaria? Apenas decidir o destino do próximo grupo.

```moi
package tickets

import moilang.library.io.Console

func balance(queue: int[], n: int): int {
    if n == 0 { return 5 }
    let before = balance(queue, n - 1)
    let order = queue[n - 1]
    if order > 0 && order <= before { return before - order }
    return before
}

func main(): int {
    let queue = [2, 4, 3]
    Console.printline(balance(queue, queue.len()))
    return 0
}
```

**Saída esperada**

```text
0
```

O caso base devolve a capacidade inicial antes de qualquer venda. Para `n = 3`, as chamadas descem de 3 para 2, 1 e 0. Só então os pedidos começam a ser processados.

| Chamada que retorna | Pedido processado | Saldo devolvido |
| --- | ---: | ---: |
| `balance(queue, 0)` | nenhum | 5 |
| `balance(queue, 1)` | 2 | 3 |
| `balance(queue, 2)` | 4 | 3 |
| `balance(queue, 3)` | 3 | 0 |

## Onde fica o custo?

Cada chamada aguarda o resultado da anterior para fazer a comparação. Há trabalho linear e até n + 1 chamadas pendentes na pilha. Para filas grandes, o laço do capítulo 9 evita esse crescimento.

O contrato exige `0 <= n && n <= queue.len()`. Se n começar negativo, subtrair um o afasta do caso base. Se ultrapassar o comprimento, a volta tentará ler além do array. Valide n ao receber dados externos.

## Confira o que aprendeu

Por que ler a posição n − 1?

<details>
<summary>Ver resposta</summary>

n conta quantos pedidos entram no cálculo. Para um pedido, a posição é 0. Para zero pedidos, o retorno antecipado evita consultar a posição -1.

</details>

---

← [13 · Quem pode alterar o saldo?](../modelagem/classes.md) · [Índice da pasta](README.md) · [15 · O que uma função genérica pode prometer?](../../abstracoes/genericos/genericos.md) →
