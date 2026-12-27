# Reflexão e referências de membros

[Índice geral](../../README.md) › [Metaprogramação](../README.md) › [Reflexão e tipos](README.md)

**Capítulo 26 de 35** · [Índice alfabético](../../indice.md)

**● 26 · Reflexão e referências de membros**

Você quer exibir um ingresso e atualizar a coluna do assento quando o cliente mudar de lugar. Guardar o número agora e guardar uma operação de leitura têm efeitos diferentes. Qual deles deve acompanhar a troca?

```moi
package tickets
import moilang.library.io.Console
import moilang.library.reflection.Class
import moilang.library.reflection.Property0
import moilang.library.reflection.Property1

class Ticket {
    public var seat: int
    private var internalId: int = 99
}

func main(): int {
    let ticket = Ticket(4)
    let model: Class<Ticket> = Ticket::class
    let column: Property1<Ticket, int> = Ticket::seat
    let current: Property0<int> = ticket::seat
    let before = column.get(ticket)
    ticket.seat = 8
    Console.printline(model.fields().len())
    Console.printline(before)
    Console.printline(current.get())
    return 0
}
```

**Saída esperada**

```text
1
4
8
```

## Conte os argumentos que faltam

| Expressão | Tipo | O que falta para ler |
| --- | --- | --- |
| `Ticket::class` | `Class<Ticket>` | Descreve a classe, sem exigir uma instância |
| `Ticket::seat` | `Property1<Ticket, int>` | Um ingresso, em `column.get(ticket)` |
| `ticket::seat` | `Property0<int>` | Nada, pois o ingresso já está associado |

O primeiro número da saída confirma que o descritor lista um campo público. O segundo é o inteiro que foi copiado antes da troca. O último vem de uma leitura feita depois da atribuição. A referência associada guarda a maneira de consultar o ingresso.

## Experimento de visibilidade

Troque `Ticket::seat` por `Ticket::internalId`. Mesmo sendo um inteiro, o campo privado não forma uma referência pública válida. A prévia emite `MOISL4038`. Restaure `seat` e experimente `column.bind(ticket).get()`. Vincular o ingresso elimina um argumento pendente.

## Quando o nome chega em tempo de execução

Um nome vindo de uma planilha só é conhecido durante a execução. O [guia de reflexão](../../../architecture/reflection-flow.md) explica quando uma leitura dinâmica exige `@Reflect` e como um valor de reserva pode esconder a ausência de um campo. Quando a coluna já é conhecida no código, uma referência tipada permite verificar o nome e o resultado durante a compilação.

## Confira o que aprendeu

Por que não usar current para imprimir uma lista de ingressos diferentes?

<details>
<summary>Ver resposta</summary>

A referência já está vinculada ao mesmo ingresso. Use `column.get(item)` para cada ingresso ou passe `column.getter()` a uma transformação de Flow.

</details>

---

← [25 · Funções de extensão e resolução de chamadas](../../tipos/extensoes/extensoes.md) · [Índice da pasta](README.md) · [27 · Gerar uma declaração como texto](../geracao/fontes.md) →
