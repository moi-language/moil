# Um recibo com campos nomeados

[Índice geral](../../README.md) › [Dados e algoritmos](../README.md) › [Registros e classes](README.md)

**Capítulo 12 de 35** · [Índice alfabético](../../indice.md)

**● 12 · Um recibo com campos nomeados** · [13 · Quem pode alterar o saldo?](classes.md)

O saldo permaneceu 3 em duas rodadas seguidas. Se o comprovante mostrar apenas esse número, o segundo cliente saberá se conseguiu entrar? Registre a decisão junto com o pedido.

```moi
package tickets

import moilang.library.io.Console

struct Receipt {
    var requested: int
    var accepted: bool
    var remaining: int
}

func reserve(available: int, requested: int): Receipt {
    if requested <= 0 || requested > available {
        return Receipt(requested, false, available)
    }
    return Receipt(requested, true, available - requested)
}

func main(): int {
    let first = reserve(5, 2)
    let second = reserve(first.remaining, 4)
    Console.printline(second.requested)
    Console.printline(second.accepted)
    Console.printline(second.remaining)
    return 0
}
```

**Saída esperada**

```text
4
false
3
```

A declaração `struct` agrupa três campos. A construção `Receipt(4, false, 3)` preenche os campos na ordem declarada. Ao consultar o resultado, o ponto escolhe o campo pelo nome. Assim `second.remaining` diz o que significa o 3.

## Leia o caminho que termina mais cedo

A função retorna logo que encontra uma razão para recusar. Nesse caminho, preserva o saldo recebido. Chegar à última linha significa que as duas razões foram descartadas. Só ali ocorre o desconto.

## Um recibo verdadeiro para a sessão errada

Troque `first.remaining` por 5 na segunda chamada. O programa imprime 4, `true` e 1. Cada recibo isolado parece plausível. Juntos, confirmam seis ingressos numa sala com cinco lugares. Passar o saldo seguinte manualmente exige disciplina. Na pasta de classes, vamos guardar o saldo junto da operação que o altera.

## Confira o que aprendeu

Qual teste revela uma troca entre o primeiro e o último campo?

<details>
<summary>Ver resposta</summary>

Use uma recusa com pedido 4 e saldo 3. Verifique ambos os campos. Com números iguais, trocar as posições poderia passar despercebido.

</details>

---

← [11 · Quando uma função altera o array](../percursos/mutacao.md) · [Índice da pasta](README.md) · [13 · Quem pode alterar o saldo?](classes.md) →
