# O que muda depois de uma venda?

[Índice geral](../../README.md) › [Linguagem](../README.md) › [Programas e variáveis](README.md)

**Capítulo 3 de 35** · [Índice alfabético](../../indice.md)

[01 · Hello, world!](hello-world.md) · [02 · O primeiro ingresso](terminal.md) · **● 03 · O que muda depois de uma venda?**

A capacidade da sala continua igual quando alguém compra dois ingressos. O saldo muda. Dê um nome a cada quantidade. Antes de rodar, preveja qual delas aparece na primeira linha.

```moi
package tickets

import moilang.library.io.Console

func main(): int {
    let capacity: int = 5
    var available = capacity
    let requested = 2
    available = available - requested
    Console.printline(capacity)
    Console.printline(available)
    return 0
}
```

**Saída esperada**

```text
5
3
```

Leia a atribuição da direita para a esquerda. Primeiro o programa calcula `5 - 2` com o saldo antigo. Só então grava 3 em `available`. O inteiro guardado em `capacity` continua valendo 5.

## Deixar o tipo explícito ou inferir?

Em `let capacity: int = 5`, o trecho após `:` exige um inteiro. Em `let requested = 2`, o compilador infere o tipo a partir do valor inicial. Troque o primeiro 5 por `"5"`. O diagnóstico `MOISL4001` indica que o valor inicial diverge da anotação. Remover `: int` apenas faria o programa começar com texto e levaria o problema até a conta. Aqui a correção é usar o literal numérico.

## Quando a atribuição falha

Troque `var available` por `let available`. A declaração continua válida. A linha que desconta os ingressos produz `MOISL4005` (`cannot assign to immutable binding`). Use `var` quando o mesmo nome precisar receber outro valor.

Se você também precisa imprimir o saldo anterior, pode preservar os dois momentos com `let before = capacity` e `let after = before - requested`. Isso evita perder o valor necessário para emitir um recibo.

## Confira o que aprendeu

E se a bilheteria precisar vender mais um ingresso?

<details>
<summary>Ver resposta</summary>

Após o primeiro desconto, escreva `available = available - 1`. A saída passa a ser 5 e 2. Uma segunda declaração inicializada com `capacity - 1` esqueceria a venda anterior.

</details>

---

← [02 · O primeiro ingresso](terminal.md) · [Índice da pasta](README.md) · [04 · Transferir a posse com SoloPointer](../memoria/posse.md) →
