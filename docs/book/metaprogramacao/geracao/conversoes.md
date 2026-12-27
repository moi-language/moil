# Conversões entre modelos com @From

[Índice geral](../../README.md) › [Metaprogramação](../README.md) › [Geração de código](README.md)

**Capítulo 29 de 35** · [Índice alfabético](../../indice.md)

[27 · Gerar uma declaração como texto](fontes.md) · [28 · Macros, processadores e templates](processadores.md) · **● 29 · Conversões entre modelos com @From**

O ingresso interno chama o assento de `seat`. A impressora espera um recibo com `place`. Os dois modelos concordam com a chave externa `number`. Como transportar o valor sem copiar o identificador interno?

```moi
package tickets
import moilang.library.io.Console

class Ticket {
    @Field(produce: "number")
    public var seat: int
    private var internalId: int = 99
}

@From(Ticket)
class Receipt {
    @Field(receive: "number")
    public var place: int
    @Default
    public var paid: bool = false
}

func main(): int {
    let receipt = Receipt.from(Ticket(8))
    Console.printline(receipt.place)
    Console.printline(receipt.paid)
    return 0
}
```

**Saída esperada**

```text
8
false
```

## Siga a chave nas duas direções

```text
Ticket.seat  →  produce "number"  →  receive "number"  →  Receipt.place
```

O compilador relaciona a chave produzida na origem à recebida no destino. `@From(Ticket)` permite construir o recibo por meio de `Receipt.from`. O campo `paid` usa o inicializador indicado por `@Default`. A conversão não cria um campo para o identificador privado.

## Compare omissão e incompatibilidade

Troque apenas `receive: "number"` por `receive: "other"`. A conversão não encontra origem para o campo obrigatório e falha com `MOISL4046`. Compare com `paid`, para o qual o modelo descreve um valor inicial.

## Uma conversão pode afetar a posse

A anotação `@From` sozinha não pede conversão implícita. Troque a primeira linha de `main` por `let receipt: Receipt = Ticket(8)`. A prévia acusa `MOISL4001`.

Com `@Implicit` no destino, a versão `0.1.0-preview.13` pode marcar a origem como movida. Nessa versão, prefira `Receipt.from(ticket)` para repetir a leitura. A [correção em desenvolvimento](../../../architecture/metaprogramming.md#reusing-the-source-of-an-implicit-conversion) usa um empréstimo de leitura quando a conversão implícita para uma variável local só produz inteiros, booleanos ou strings. Se o destino receber um array ou outro objeto, não presuma que poderá reutilizar a origem.

## Confira o que aprendeu

Se a impressora mudar apenas o nome local de place para position, a chave também deve mudar?

<details>
<summary>Ver resposta</summary>

Não. Mantenha a chave recebida como `number` e atualize o acesso no código da impressora. Essa separação permite que os dois modelos evoluam com nomes locais diferentes.

</details>

---

← [28 · Macros, processadores e templates](processadores.md) · [Índice da pasta](README.md) · [30 · Serializar e restaurar um recibo JSON](../../serializacao/formatos/json.md) →
