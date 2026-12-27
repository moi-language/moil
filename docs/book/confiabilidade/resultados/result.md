# Propagar um erro sem perder sua posição

[Índice geral](../../README.md) › [Erros e testes](../README.md) › [Ausência e falha](README.md)

**Capítulo 20 de 35** · [Índice alfabético](../../indice.md)

[19 · Distinguir zero de ausência](option.md) · **● 20 · Propagar um erro sem perder sua posição**

O código de um ingresso chega como pares de dígitos hexadecimais. Cada par representa um byte. Precisamos distinguir um código vazio, que aqui é válido, de um código malformado. A biblioteca oferece um erro com a posição do problema.

```moi
package tickets
import moilang.library.io.Console
import moilang.library.binary.ByteBuffer
import moilang.library.core.Result
import moilang.library.core.Success
import moilang.library.core.Failure
import moilang.library.encoding.Hex
import moilang.library.encoding.HexError

func size(text: string): Result<int, HexError> {
    let bytes = Hex().decode(text)!
    return Success<int>(bytes.count())
}

func main(): int {
    Console.printline(size("4142").valueOr(-1))
    Console.printline(size("").valueOr(-1))
    let invalid = size("4Z")
    match invalid {
        Result.Success(n) -> Console.printline(n),
        Result.Failure(reason) -> Console.printline(reason.offset)
    }
    return 0
}
```

**Saída esperada**

```text
2
0
1
```

## Acompanhe os três caminhos

- Em `4142`, o decodificador produz dois bytes. A função extrai o buffer, conta os bytes e devolve um sucesso.
- Uma string vazia produz zero bytes. O valor padrão -1 de `valueOr` fica sem uso.
- Em `4Z`, o segundo caractere é inválido. A posição começa em zero, portanto o campo `offset` vale 1.

## O que faz o ponto de exclamação?

O sufixo em `decode(text)!` extrai o conteúdo no sucesso. Na falha, a função devolve o erro sem executar a contagem. O tipo de sucesso muda de `ByteBuffer` para `int`, enquanto o erro continua sendo `HexError`. Já um `!` colocado antes de uma condição booleana nega a condição.

## Escolher onde tratar o erro

Em `main`, o padrão `Result.Failure(reason)` dá nome ao erro para consultar sua posição. Usar `valueOr(0)` nessa última chamada apagaria a diferença entre falha e entrada vazia. Consulte o [decodificador](../../../../bootstrap/library/encoding/Hex.moi) e o [contrato de Result](../../../../bootstrap/library/core/Result.moi).

## Confira o que aprendeu

O que acontece se faltar o último dígito de 4142?

<details>
<summary>Ver resposta</summary>

Em 414, o primeiro par está completo. Falta o dígito na posição 3. Substitua 4Z por 414 na última consulta para confirmar.

</details>

---

← [19 · Distinguir zero de ausência](option.md) · [Índice da pasta](README.md) · [21 · Testar propriedades de uma venda](../verificacao/testes.md) →
