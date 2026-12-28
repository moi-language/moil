# MON · Moi Object Notation

[Índice geral](../../README.md) › [Serialização e MON](../README.md) › [MON · Moi Object Notation](README.md)

**Capítulo 32 de 35** · [Índice alfabético](../../indice.md)

**● 32 · MON · Moi Object Notation** · [33 · Importar um contrato MON como tipo](contratos.md)

Uma filial precisa calcular o preço de ingressos sem consultar o servidor. O produtor pode enviar um contrato chamado `Fare`, contendo o preço unitário em centavos e uma operação para calcular o total. Vamos construir o contrato, codificá-lo, recuperá-lo e só então solicitar a execução.

O exemplo usa o formato de objetos escalares de **MON v1**. A [especificação do repositório](../../../mon.md) também usa o nome Moilang Object Notation.

```moi
package tickets
import moilang.library.io.Console
import moilang.library.serialization.mon.Mon
import moilang.library.serialization.mon.MonField
import moilang.library.serialization.mon.MonMethod
import moilang.library.serialization.mon.MonObject
import moilang.library.serialization.mon.MonOp
import moilang.library.serialization.mon.MonValue

func main(): int {
    let number = MonValue.integerTag()
    let price = MonField("price", MonValue(number, 350))
    let body = [MonOp.argument(0), MonOp.field(0), MonOp.multiply()]
    let total = MonMethod("total", [number], number, body)
    let fare = MonObject("Fare", 1, [price], [total])
    let codec = Mon()
    let encoded = codec.encode(fare)
    if !encoded.isSuccess() { return 1 }
    let bytes = encoded.valueOr([])
    let decoded = codec.decode(bytes)
    if !decoded.isSuccess() { return 2 }
    let copy = decoded.valueOr(MonObject("", 0, [], []))
    if copy.name != "Fare" || copy.version != 1 { return 3 }
    let result = copy.invoke("total", [MonValue(number, 2)])
    if !result.isSuccess() { return 4 }
    Console.printline(result.valueOr(MonValue(number, 0)).value)
    Console.printline(copy.invoke("total", [MonValue(number, 100)]).isSuccess())
    return 0
}
```

**Saída esperada**

```text
700
false
```

## O que viaja nos bytes?

- O campo `price` contém um inteiro de valor 350. A etiqueta `integerTag()` identifica um inteiro com sinal de 16 bits no formato.
- O método `total` declara um parâmetro inteiro e um resultado inteiro. O corpo é uma sequência de instruções portáteis.
- O objeto se chama `Fare`. A revisão 1 do contrato da bilheteria pode mudar sem alterar a versão do formato MON.

Neste exemplo, os bytes compactos ocupam 31 posições. `decode` verifica a estrutura sem executar o cálculo. Antes da chamada, o consumidor confere o nome e a revisão. Em uma integração real, confira também a origem dos dados e a assinatura esperada.

## Execute o método no papel

| Instrução | Pilha após a instrução |
| --- | --- |
| `argument(0)` | `[2]` |
| `field(0)` | `[2, 350]` |
| `multiply()` | `[700]` |

O índice do campo faz parte do contrato. Se mudar a ordem dos campos, reveja as instruções que os leem.

## Por que cem ingressos falham?

O limite positivo é 32 767. O cálculo de 100 ingressos chega a 35 000. A validação da assinatura foi bem-sucedida, mas a execução falha por estouro. Compare 93 e 94 ingressos. O primeiro total é 32 550 e o segundo é 32 900.

Para inspecionar uma falha, trate o `Result` como no [capítulo de erros](../../confiabilidade/resultados/result.md). Um método sem corpo pode ser descrito e transportado. Invocá-lo retorna erro 5. Os argumentos incompatíveis levam ao erro 6 e o estouro aritmético ao erro 7. Veja [MonMethod](../../../../bootstrap/library/serialization/mon/MonMethod.moi).

## Confira o que aprendeu

O que acontece se a operação receber apenas uma assinatura?

<details>
<summary>Ver resposta</summary>

Substitua o último argumento de `MonMethod` por `[]`. O contrato ainda pode ser codificado. A primeira invocação falha e o programa devolve 4, o código escolhido em `main` para sinalizar esse caminho.

</details>

---

← [31 · CSV com vírgulas, aspas e campos vazios](../formatos/csv.md) · [Índice da pasta](README.md) · [33 · Importar um contrato MON como tipo](contratos.md) →
