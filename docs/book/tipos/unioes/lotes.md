# Variantes genéricas e argumentos variádicos

[Índice geral](../../README.md) › [Tipos compostos e extensões](../README.md) › [Uniões discriminadas](README.md)

**Capítulo 24 de 35** · [Índice alfabético](../../indice.md)

[23 · Enum como união discriminada](unioes.md) · **● 24 · Variantes genéricas e argumentos variádicos**

Uma excursão reserva vários lugares na mesma fila. O sistema recebe um rótulo e uma quantidade variável de identificadores. Alguns cinemas usam números e outros usam códigos de texto. Como preservar o tipo de todos os identificadores de um lote?

```moi
package tickets
import moilang.library.io.Console

enum Batch<T> {
    Empty,
    Seats(string, T...)
}

func count<T>(batch: Batch<T>): int {
    return match batch {
        Batch.Empty -> 0,
        Batch.Seats(row, seats) -> seats.len()
    }
}

func main(): int {
    let empty: Batch<int> = Batch.Empty
    let rest = [9, 10]
    let group = Batch.Seats("A", 8, rest...)
    Console.printline(count(empty))
    Console.printline(count(group))
    return 0
}
```

**Saída esperada**

```text
0
3
```

## Três leituras das reticências

- Na declaração `Seats(string, T...)`, o primeiro argumento é obrigatório. A última posição aceita zero ou mais valores do mesmo tipo `T`.
- Na construção `Batch.Seats("A", 8, rest...)`, a expansão acrescenta os valores de `rest` após o 8, na ordem original.
- No padrão `Batch.Seats(row, seats)`, o compilador reúne a parte variável em **um** array `T[]`. Aqui `row` vale `"A"` e `seats` contém 8, 9 e 10.

## Quando o compilador precisa de uma pista

Remova `: Batch<int>` da declaração de `empty`. A variante sem dados não fornece evidência para determinar `T`, e a prévia emite `MOISL4031`. Restaure a anotação. Em seguida, experimente `let group: Batch<int> = Batch.Seats("A")`. A contagem será zero, mas o lote ainda identifica a fila A.

## Uma contagem perde informação

`Empty` e `Seats("A")` chegam ao mesmo número por caminhos diferentes. Para um relatório de ocupação, a soma pode bastar. Para decidir se alguém abriu um lote para a fila A, preserve a variante até fazer o `match`. Veja como a biblioteca mantém essa distinção em [Result](../../confiabilidade/resultados/result.md).

## Confira o que aprendeu

Como representar as poltronas A8 e A9 por texto?

<details>
<summary>Ver resposta</summary>

Use `let group = Batch.Seats("A", "A8", "A9")`. A função genérica conta dois itens. Misturar `"A8"` com o inteiro 9 exigiria dois tipos para o mesmo parâmetro.

</details>

---

← [23 · Enum como união discriminada](unioes.md) · [Índice da pasta](README.md) · [25 · Funções de extensão e resolução de chamadas](../extensoes/extensoes.md) →
