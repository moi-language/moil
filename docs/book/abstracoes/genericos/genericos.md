# O que uma função genérica pode prometer?

[Índice geral](../../README.md) › [Tipos e contratos](../README.md) › [Genéricos, interfaces e traits](README.md)

**Capítulo 15 de 35** · [Índice alfabético](../../indice.md)

**● 15 · O que uma função genérica pode prometer?** · [16 · Políticas de preço com interfaces](interfaces.md) · [17 · Implementar um contrato com impl](trait.md)

Na tela da bilheteria, algumas listas começam com números de sessão e outras com nomes de salas. Queremos recuperar o primeiro elemento ou um valor padrão, preservando o tipo de cada lista.

```moi
package tickets

import moilang.library.io.Console

func firstOr<T>(items: T[], fallback: T): T {
    if items.len() == 0 { return fallback }
    return items[0]
}

func main(): int {
    let sessions: int[] = []
    let rooms = ["Norte", "Sul"]
    Console.printline(firstOr<int>(sessions, 7))
    Console.printline(firstOr<string>(rooms, "Livre"))
    return 0
}
```

**Saída esperada**

```text
7
Norte
```

O `T` entre sinais de menor e maior introduz um parâmetro de tipo. Na primeira chamada, substitua mentalmente cada `T` por `int`. A função recebe um array de inteiros, recebe um inteiro de reserva e devolve um inteiro. Na segunda, a mesma relação vale para `string`.

## Tente quebrar a relação

Passe `"7"` no lugar de 7. A escolha explícita de `int` torna esse texto incompatível com o segundo parâmetro. Corrija o argumento. Converter toda a lista para texto apenas para acomodar o valor padrão mudaria também o tipo que o restante do programa recebe.

Observe a ordem das operações. Testar o comprimento depois de ler `items[0]` deixaria justamente a lista vazia sem proteção.

## Confira o que aprendeu

Como saber se 7 veio da lista ou da reserva?

<details>
<summary>Ver resposta</summary>

Só com o valor devolvido, não dá para distinguir. Se essa diferença importar, represente a ausência explicitamente. O capítulo 19 mostra como fazer isso com `Option`.

</details>

---

← [14 · Reconstituir o saldo por recursão](../../dados/recursao/recursao.md) · [Índice da pasta](README.md) · [16 · Políticas de preço com interfaces](interfaces.md) →
