# Distinguir zero de ausência

[Índice geral](../../README.md) › [Erros e testes](../README.md) › [Ausência e falha](README.md)

**Capítulo 19 de 35** · [Índice alfabético](../../indice.md)

**● 19 · Distinguir zero de ausência** · [20 · Propagar um erro sem perder sua posição](result.md)

Uma sessão lotada tem zero vagas. Uma sessão que ninguém cadastrou ainda não tem saldo conhecido. Se as duas consultas retornarem o número zero, como o atendente poderá escolher a mensagem correta?

```moi
package tickets

import moilang.library.io.Console
import moilang.library.core.Option
import moilang.library.core.Some

func main(): int {
    let seats: Option<int> = Some(0)
    Console.printline(seats.isSome())
    Console.printline(seats.valueOr(9))
    Console.printline(seats.take())
    Console.printline(seats.isNone())
    Console.printline(seats.valueOr(9))
    return 0
}
```

**Saída esperada**

```text
true
0
0
true
9
```

O tipo `Option<int>` permite representar a presença ou ausência de um inteiro. `Some(0)` guarda um valor presente. A primeira consulta com `valueOr` encontra esse valor e ignora a reserva 9.

## Propriedades que podem começar vazias

Uma propriedade `public var seats: Option<int[]>` pode começar sem lista. A forma obrigatória `public var seats: int[]` exige uma lista durante a construção, mesmo que a lista esteja vazia. Compare os [dois construtores da bilheteria](../../dados/modelagem/inicializacao.md).

## Ler ou retirar?

`take()` devolve o conteúdo neste caso e deixa a opção vazia. A chamada a `isNone()` confirma a transição. O último 9 é a reserva escolhida pelo programa. Nenhum ingresso foi devolvido.

Se uma consulta da interface consumir o valor, atualizar a tela pode mudar o que aparece. Use uma consulta sem retirada para exibir o saldo e teste a presença antes de decidir entre “lotada” e “sessão desconhecida”.

## Confira o que aprendeu

O que se perde ao usar sempre `valueOr(0)`?

<details>
<summary>Ver resposta</summary>

O zero presente e a ausência levam à mesma impressão. Use `isSome()` para decidir se há dados antes de escolher o texto da tela.

</details>

---

← [18 · Passar comportamento e capturar valores](../../abstracoes/funcoes/funcoes-valores.md) · [Índice da pasta](README.md) · [20 · Propagar um erro sem perder sua posição](result.md) →
