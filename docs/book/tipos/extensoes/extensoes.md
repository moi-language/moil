# Funções de extensão e resolução de chamadas

[Índice geral](../../README.md) › [Tipos compostos e extensões](../README.md) › [Funções de extensão](README.md)

**Capítulo 25 de 35** · [Índice alfabético](../../indice.md)

**● 25 · Funções de extensão e resolução de chamadas**

Uma função de extensão permite declarar uma operação fora do tipo e chamá-la com o objeto à esquerda do ponto. Esse objeto é o **receptor**.

> **No [roadmap da Moi](../../../roadmap/stages.md#extension-functions)** está prevista a declaração individual `extension Tipo.metodo()`. Ainda não há versão ou data definida. O Moil `0.1.0-preview.13` rejeita essa declaração.

## O que funciona hoje

Neste relatório, um assento positivo indica uma venda e zero indica uma entrada cancelada. Compare `sold(seats)` com `seats.flow()`.

```moi
package tickets
import moilang.library.io.Console
import moilang.library.collections.array.Array
import moilang.library.flow.Flow

func sold(seats: Array<int>): int {
    return seats.flow().filter((n) -> n > 0).count()
}

func main(): int {
    let seats = Array<int>()
    seats.append(8)
    seats.append(0)
    seats.append(9)
    Console.printline(sold(seats))
    Console.printline(Flow.fromList(seats).count())
    return 0
}
```

**Saída esperada**

```text
2
3
```

O primeiro número conta as entradas positivas. O segundo conta todas as entradas. Para percorrer a mesma coleção, a primeira consulta usa `seats.flow()` e a outra chama a fábrica `Flow.fromList(seats)`.

## Por que o ponto funciona em um caso e falha em outro?

O compilador [procura uma fábrica compatível para flow](../../../../bootstrap/src/codegen/ScopeEmit.moi). Essa adaptação específica não transforma uma função livre em método. Se trocar `sold(seats)` por `seats.sold()`, a prévia falha com `MOISL3001`. Confira primeiro em que tipo o método foi declarado e quais funções o módulo importa.

## Como reconhecer a sintaxe planejada

O trecho abaixo exemplifica a proposta. Ele foi aceito pelo compilador de referência e é um **teste negativo** no Moil atual.

```text
package tickets
class Ticket { public var price: int }
extension Ticket.pair(): int { return price * 2 }
func main(): int { return Ticket(350).pair() - 700 }
```

Com o Moil atual, `MOISL2001` aponta para `extension`. A forma em bloco `extension Ticket { func pair(): int { return price * 2 } }` também foi rejeitada. Apenas a declaração individual acima está indicada como planejada aqui. A cor da palavra em um editor pode vir de uma gramática que cobre outras versões.

Para migrar o cálculo agora, declare `func pair(ticket: Ticket): int { return ticket.price * 2 }` e chame `pair(Ticket(350))`. Se vários tipos precisarem oferecer a mesma operação a uma função genérica, considere [trait e impl](../../abstracoes/genericos/trait.md).

## Como outras linguagens escrevem o receptor

Em [Kotlin](https://kotlinlang.org/docs/extensions.html), o tipo aparece antes do ponto na declaração. A resolução de uma extensão depende do tipo declarado do receptor.

```kotlin
class Ticket(val price: Int)
fun Ticket.pair(): Int = price * 2
```

Em [C#](https://learn.microsoft.com/en-us/dotnet/csharp/programming-guide/classes-and-structs/extension-methods), a forma clássica marca o primeiro parâmetro com `this` em uma classe estática.

```csharp
public record Ticket(int Price);
public static class TicketExtensions {
    public static int Pair(this Ticket ticket) => ticket.Price * 2;
}
```

Em ambos os exemplos a chamada tem aparência de método. As regras dessas linguagens para conflitos entre nomes e visibilidade não definem a futura semântica de Moi.

## Confira o que aprendeu

O identificador extension é reservado por essa prévia?

<details>
<summary>Ver resposta</summary>

A declaração local `let extension = 8` foi aceita. Isso mostra que o compilador aceita o nome nessa posição. É a declaração de extensão no topo do arquivo que falha.

</details>

---

← [24 · Variantes genéricas e argumentos variádicos](../unioes/lotes.md) · [Índice da pasta](README.md) · [26 · Reflexão e referências de membros](../../metaprogramacao/reflexao/referencias.md) →
