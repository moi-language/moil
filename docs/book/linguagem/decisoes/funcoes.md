# Uma regra que pode ser testada

[Índice geral](../../README.md) › [Linguagem](../README.md) › [Decisões e funções](README.md)

**Capítulo 7 de 35** · [Índice alfabético](../../indice.md)

[06 · Vender o último lugar](condicoes.md) · **● 07 · Uma regra que pode ser testada** · [08 · Decisões com enum e match](match.md)

Para experimentar cinco pedidos sem editar cinco vezes a mesma linha, dê um nome à decisão. A função abaixo responde a uma pergunta e deixa o desconto a cargo de quem a chamou.

```moi
package tickets

import moilang.library.io.Console

func accepts(available: int, requested: int): bool {
    return requested > 0 && requested <= available
}

func main(): int {
    Console.printline(accepts(5, -1))
    Console.printline(accepts(5, 0))
    Console.printline(accepts(5, 4))
    Console.printline(accepts(5, 5))
    Console.printline(accepts(5, 6))
    return 0
}
```

**Saída esperada**

```text
false
false
true
true
false
```

Em `accepts(5, 4)`, o primeiro argumento fornece o valor de `available` e o segundo fornece o de `requested`. O tipo depois de `)` descreve o resultado. A comparação já produz o `bool` que a função promete devolver.

## Diagnostique uma alteração por vez

1. Chame `accepts(5)`. O erro `MOISL4006` informa que faltou um argumento. Passe também o pedido.
2. Use `accepts(5, "4")`. Agora há dois argumentos, mas `MOISL4007` aponta a incompatibilidade de tipo. Passe o número 4.
3. Mantenha a assinatura e substitua o corpo por `return requested`. O erro `MOISL4011` ocorre na saída da função. Restaure a expressão lógica.

## O erro que os tipos não detectam

Inverta os argumentos de `accepts(5, 4)`. Ambos são inteiros e a chamada continua bem formada. Mas agora você está pedindo cinco ingressos a uma sala com quatro lugares. Escolha pelo menos um teste com valores diferentes para detectar a inversão.

## Confira o que aprendeu

Depois de cinco chamadas, quantos ingressos foram vendidos?

<details>
<summary>Ver resposta</summary>

Nenhum. Cada chamada consulta a regra usando os dois números fornecidos. Para efetivar a venda, quem chama precisa atualizar o saldo quando receber `true`.

</details>

---

← [06 · Vender o último lugar](condicoes.md) · [Índice da pasta](README.md) · [08 · Decisões com enum e match](match.md) →
