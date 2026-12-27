# Quando interromper uma fila

[Índice geral](../../README.md) › [Dados e algoritmos](../README.md) › [Arrays e percursos](README.md)

**Capítulo 10 de 35** · [Índice alfabético](../../indice.md)

[09 · Percorrer uma fila de pedidos](fila.md) · **● 10 · Quando interromper uma fila** · [11 · Quando uma função altera o array](mutacao.md)

Uma máquina registra pedidos positivos, envia zero quando não houve venda e usa -1 para encerrar o turno. A lista pode conter registros do turno seguinte. Como somar apenas o primeiro turno?

```moi
package tickets
import moilang.library.io.Console

func main(): int {
    let orders = [2, 0, 1, -1, 3]
    var total = 0
    for order in orders {
        if order == -1 { break }
        if order == 0 { continue }
        total = total + order
    }
    Console.printline(total)
    return 0
}
```

**Saída esperada**

```text
3
```

## Pular um registro ou encerrar o percurso?

Em cada volta de `for order in orders`, o nome `order` recebe o próximo valor. Para 2, o total sobe para 2. Para zero, `continue` pula o restante da volta. Para 1, o total sobe para 3. Ao encontrar -1, `break` encerra o laço inteiro e deixa o último 3 de fora.

Troque o primeiro `break` por `continue`. A saída vira 6. O erro está no significado do marcador. Ignorar o fim de um turno mistura vendas de dois períodos.

## Escolher entre for e while

Aqui basta observar os valores. Use o índice explícito do laço anterior quando precisar consultar uma posição vizinha. No [teste de iteração](../../../../bootstrap/fixtures/projects/forIteration/Main.moi), procure também o percurso de um objeto que fornece seu próprio iterador.

## Confira o que aprendeu

Remover o teste do zero mudaria a soma?

<details>
<summary>Ver resposta</summary>

Não. Somar zero preserva o total. Mas se também contássemos vendas, um registro vazio poderia aumentar o contador. O descarte explícito preserva a regra.

</details>

---

← [09 · Percorrer uma fila de pedidos](fila.md) · [Índice da pasta](README.md) · [11 · Quando uma função altera o array](mutacao.md) →
