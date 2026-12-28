# Vender o último lugar

[Índice geral](../../README.md) › [Linguagem](../README.md) › [Decisões e funções](README.md)

**Capítulo 6 de 35** · [Índice alfabético](../../indice.md)

**● 06 · Vender o último lugar** · [07 · Uma regra que pode ser testada](funcoes.md) · [08 · Decisões com enum e match](match.md)

Tente descontar seis de cinco. O resultado matemático é válido, mas você prometeu um lugar que não existe. Agora só vamos descontar um pedido se ele for positivo e couber na sala.

```moi
package tickets

import moilang.library.io.Console

func main(): int {
    var available = 5
    let requested = 5
    if requested > 0 && requested <= available {
        available = available - requested
        Console.printline("vendido")
    } else {
        Console.printline("recusado")
    }
    Console.printline(available)
    return 0
}
```

**Saída esperada**

```text
vendido
0
```

O operador `&&` exige que as duas comparações sejam verdadeiras. Quando a condição é falsa, o programa executa o bloco `else`. A última impressão fica fora dos dois blocos para mostrar o saldo em qualquer caminho.

## Um único caractere muda a regra

Troque `<=` por `<` e execute de novo. O programa passa na verificação, recusa o pedido e deixa os cinco lugares vazios. Pedidos de dois ou seis lugares não revelariam o defeito. O teste decisivo é o empate entre pedido e saldo.

| Pedido | Decisão | Saldo a partir de 5 |
| ---: | --- | ---: |
| -1 | recusado | 5 |
| 0 | recusado | 5 |
| 4 | vendido | 1 |
| 5 | vendido | 0 |
| 6 | recusado | 5 |

## O que pode aparecer depois de `if`?

Substitua a condição inteira por `requested`. O erro `MOISL4010` pede um `bool`. Em Moi você precisa dizer qual propriedade do número deseja testar. Para comparar igualdade use `==`. O sinal simples `=` serve para atribuir um valor.

## Confira o que aprendeu

Por que não basta verificar o limite superior?

<details>
<summary>Ver resposta</summary>

Com pedido -1, a conta seria `5 - (-1)`. A sala ganharia um lugar. A comparação `requested > 0` impede isso e também rejeita a venda de zero ingressos.

</details>

---

← [05 · Empréstimos e exclusividade](../memoria/emprestimos.md) · [Índice da pasta](README.md) · [07 · Uma regra que pode ser testada](funcoes.md) →
