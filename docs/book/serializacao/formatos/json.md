# Serializar e restaurar um recibo JSON

[Índice geral](../../README.md) › [Serialização e MON](../README.md) › [JSON e CSV](README.md)

**Capítulo 30 de 35** · [Índice alfabético](../../indice.md)

**● 30 · Serializar e restaurar um recibo JSON** · [31 · CSV com vírgulas, aspas e campos vazios](csv.md)

O painel da sala recebe um texto JSON. Para enviar um recibo e reconstruí-lo, os dois lados precisam concordar sobre o nome do campo, seu tipo e o tratamento de chaves desconhecidas.

```moi
package tickets
import moilang.library.io.Console
import moilang.library.serialization.json.Json

@Codec
@Strict
class Receipt {
    @Field(produce: "seat_id", receive: "seat_id")
    public var seat: int
    private var internalId: int = 99
}

func main(): int {
    let encoded = Json.toString(Receipt(8))
    if !encoded.isSuccess() { return 1 }
    let text = encoded.valueOr("")
    Console.printline(text)
    let decoded = Json.from<Receipt>(text)
    if !decoded.isSuccess() { return 2 }
    Console.printline(decoded.valueOr(Receipt(0)).seat)
    Console.printline(Json.from<Receipt>("{\"seat_id\":8,\"extra\":0}").isSuccess())
    return 0
}
```

**Saída esperada**

```text
{"seat_id":8}
8
false
```

## Duas operações, dois tipos de erro

`Json.toString` recebe um objeto e produz um resultado que pode conter texto. `Json.from<Receipt>` recebe o texto e usa o argumento de tipo para selecionar o modelo de destino. A anotação `@Codec` habilita as duas direções. O campo privado ficou fora da representação. Confira as chaves emitidas antes de publicar um contrato.

A primeira linha mostra o documento enviado. A segunda confirma que o número foi recuperado. Na terceira, o documento tem sintaxe JSON válida, mas `@Strict` recusa a chave `extra`.

## O teste de ida e volta não basta

Imagine que os dois programas da sua equipe troquem simultaneamente a chave para `seat`. O teste de ida e volta ainda passaria. Uma impressora antiga que espera `seat_id` deixaria de funcionar. Guarde também um teste que compare a saída com o documento esperado por um consumidor externo.

| Experimento | O que observar |
| --- | --- |
| Trocar apenas `receive` para `legacy` | O texto emitido permanece igual e o programa sai com código 2 na reconstrução. |
| Retirar `@Strict` | A entrada com a chave adicional passa a ser aceita. |
| Substituir o valor numérico por uma string no documento recebido | O texto pode ser JSON válido e ainda contrariar o tipo do campo. |

Se o transporte usa bytes, o par correspondente é `Json.encode` e `Json.decode<Receipt>`. O [guia dos codecs](../../../architecture/codecs.md) mostra como recuperar a posição e a causa de uma falha.

## Confira o que aprendeu

Por que verificar isSuccess antes de escolher o recibo de reserva?

<details>
<summary>Ver resposta</summary>

Sem a verificação, o assento 0 poderia aparecer tanto após uma falha quanto em uma resposta válida que contivesse esse número. Trate o erro antes de consultar o campo.

</details>

---

← [29 · Conversões entre modelos com @From](../../metaprogramacao/geracao/conversoes.md) · [Índice da pasta](README.md) · [31 · CSV com vírgulas, aspas e campos vazios](csv.md) →
