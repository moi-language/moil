# Percorrer uma fila de pedidos

[Índice geral](../../README.md) › [Dados e algoritmos](../README.md) › [Arrays e percursos](README.md)

**Capítulo 9 de 35** · [Índice alfabético](../../indice.md)

**● 09 · Percorrer uma fila de pedidos** · [10 · Quando interromper uma fila](for.md) · [11 · Quando uma função altera o array](mutacao.md)

Agora cada venda altera a decisão seguinte. Dois ingressos saem primeiro. Um grupo de quatro chega antes de um grupo de três. O que acontece com o último grupo se a bilheteria continuar atendendo após uma recusa?

```moi
package tickets

import moilang.library.io.Console

func accepts(available: int, requested: int): bool {
    return requested > 0 && requested <= available
}

func main(): int {
    let queue: int[] = [2, 4, 3]
    var available = 5
    var i = 0
    while i < queue.len() {
        let requested = queue[i]
        if accepts(available, requested) {
            available = available - requested
        }
        Console.printline(available)
        i = i + 1
    }
    return 0
}
```

**Saída esperada**

```text
3
3
0
```

Os colchetes têm três papéis. Em `int[]` indicam o tipo do array. Em `[2, 4, 3]` reúnem seus valores. Em `queue[i]` selecionam o elemento na posição atual.

| Índice | Pedido | Antes | Depois |
| ---: | ---: | ---: | ---: |
| 0 | 2 | 5 | 3 |
| 1 | 4 | 3 | 3 |
| 2 | 3 | 3 | 0 |

Quando `i` chega a 3, a condição do `while` fica falsa. Há três pedidos e o último índice é 2. Escrever `i <= queue.len()` tentaria ler uma posição inexistente. Não dependa da reação da máquina virtual a esse acesso.

## Um programa que nunca termina

Imagine mover `i = i + 1` para dentro do `if`. No índice 1, quatro pessoas pedem os três lugares restantes. O saldo fica igual, o índice também, e a próxima volta repete a mesma recusa. Ao revisar um laço, procure o que faz a condição mudar em **cada** caminho.

## Confira o que aprendeu

E se o grupo de quatro chegasse primeiro?

<details>
<summary>Ver resposta</summary>

Com `[4, 2, 3]`, os saldos seriam 1, 1 e 1. A soma dos pedidos é a mesma. A ordem decide quem consegue entrar.

</details>

---

← [08 · Decisões com enum e match](../../linguagem/decisoes/match.md) · [Índice da pasta](README.md) · [10 · Quando interromper uma fila](for.md) →
