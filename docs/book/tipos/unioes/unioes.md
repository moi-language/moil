# Enum como união discriminada

[Índice geral](../../README.md) › [Tipos compostos e extensões](../README.md) › [Uniões discriminadas](README.md)

**Capítulo 23 de 35** · [Índice alfabético](../../indice.md)

**● 23 · Enum como união discriminada** · [24 · Variantes genéricas e argumentos variádicos](lotes.md)

O [primeiro modelo de decisão](../../linguagem/decisoes/match.md) dizia apenas se a venda foi aprovada. Agora a impressora precisa do número do assento quando a venda é confirmada. Em caso de recusa, precisa do motivo. Durante a espera ainda não há nenhum dos dois.

Uma **união discriminada** é um tipo que reúne alternativas identificadas por uma variante. Em Moi, um `enum` com dados associados expressa esse tipo de união. A variante identifica o caso e determina quais valores ele carrega.

```moi
package tickets
import moilang.library.io.Console

enum Sale {
    Pending,
    Sold(int),
    Refused(string)
}

func describe(sale: Sale): string {
    return match sale {
        Sale.Pending -> "aguarde",
        Sale.Sold(seat) -> "lugar ${seat}",
        Sale.Refused(reason) -> reason
    }
}

func main(): int {
    Console.printline(describe(Sale.Pending))
    Console.printline(describe(Sale.Sold(8)))
    Console.printline(describe(Sale.Refused("lotado")))
    return 0
}
```

**Saída esperada**

```text
aguarde
lugar 8
lotado
```

## Como ler o tipo

| Valor | Variante | Dados disponíveis dentro do braço |
| --- | --- | --- |
| `Sale.Pending` | Pendente | Nenhum |
| `Sale.Sold(8)` | Vendida | `seat` do tipo `int` |
| `Sale.Refused("lotado")` | Recusada | `reason` do tipo `string` |

A mesma grafia tem dois papéis. Na chamada `Sale.Sold(8)`, você constrói um valor. No padrão `Sale.Sold(seat)`, você reconhece a variante e dá um nome local ao conteúdo. Cada braço de `describe` produz uma `string`, embora os dados de entrada sejam diferentes.

Uma `struct` com campos `sold`, `seat` e `reason` permite preencher os três ao mesmo tempo. O código teria de explicar o que significa uma venda aprovada com motivo de recusa. O enum elimina essa combinação. Ele ainda aceita `Sold(-1)`. A validade do número do assento continua sendo uma regra do domínio.

## Três erros diferentes

1. Passe `Sale.Sold("8")`. O construtor espera um inteiro e acusa `MOISL4007`.
2. Escreva `Sale.Sold(seat, row)` no padrão. A variante guarda apenas um dado. O compilador emite `MOISL4051`.
3. Remova o braço de `Pending`. O compilador aponta a ausência com `MOISL4004`. Um braço `_` esconderia a necessidade de decidir o destino de uma nova variante.

## A mesma venda em outras linguagens

Os trechos abaixo comparam a modelagem. São exemplos independentes, para ler na linguagem indicada.

### TypeScript · discriminar por uma propriedade

```typescript
type Sale =
  | { kind: "pending" }
  | { kind: "sold"; seat: number }
  | { kind: "refused"; reason: string };

function describe(sale: Sale): string {
  switch (sale.kind) {
    case "pending": return "aguarde";
    case "sold": return "lugar " + sale.seat;
    case "refused": return sale.reason;
    default: {
      const missing: never = sale;
      return missing;
    }
  }
}
```

O operador `|` também admite uma união como `number | string`. Na [união discriminada do TypeScript](https://www.typescriptlang.org/docs/handbook/2/narrowing.html#discriminated-unions), a propriedade literal `kind` permite ao compilador restringir o tipo. A atribuição a `never` acusa um caso esquecido. Em Moi, o nome da variante cumpre o papel de discriminador.

### Java · fechar a hierarquia

```java
sealed interface Sale permits Pending, Sold, Refused {}
record Pending() implements Sale {}
record Sold(int seat) implements Sale {}
record Refused(String reason) implements Sale {}
```

Cada caso é um tipo que implementa a interface. O [switch com padrões do Java 21](https://docs.oracle.com/en/java/javase/21/language/pattern-matching-switch.html) pode verificar a cobertura de uma hierarquia selada. Um `case Sold(int seat)` extrai o dado do registro.

### C# · distinguir enum, registros e união

```csharp
abstract record Sale {
    public sealed record Pending() : Sale;
    public sealed record Sold(int Seat) : Sale;
    public sealed record Refused(string Reason) : Sale;
}
```

O [enum de C#](https://learn.microsoft.com/en-us/dotnet/csharp/language-reference/builtin-types/enum) associa nomes a valores integrais. Os registros acima permitem associar dados a cada caso, mas a base abstrata por si só não fecha o conjunto de subclasses. A [referência de tipos união de C#](https://learn.microsoft.com/en-us/dotnet/csharp/language-reference/builtin-types/union) também descreve `union` para versões que oferecem o recurso. Verifique a versão do compilador antes de adotar essa sintaxe.

### Rust e F# · variantes como ferramenta central de modelagem

```rust
enum Sale { Pending, Sold(i32), Refused(String) }

fn describe(sale: Sale) -> String {
    match sale {
        Sale::Pending => "aguarde".into(),
        Sale::Sold(seat) => format!("lugar {seat}"),
        Sale::Refused(reason) => reason,
    }
}
```

```fsharp
type Sale = Pending | Sold of int | Refused of string

let describe sale =
    match sale with
    | Pending -> "aguarde"
    | Sold seat -> $"lugar {seat}"
    | Refused reason -> reason
```

Em [Rust](https://doc.rust-lang.org/book/ch06-01-defining-an-enum.html) e [F#](https://learn.microsoft.com/en-us/dotnet/fsharp/language-reference/discriminated-unions), a declaração reúne as alternativas com seus dados. Leia `Sold of int`, `Sold(i32)` e `Sold(int)` como três maneiras de modelar uma venda com um número. A semelhança na modelagem não determina a representação em memória nem as regras de posse.

## Confira o que aprendeu

O que muda se uma venda confirmada precisar também do identificador da sessão?

<details>
<summary>Ver resposta</summary>

Declare `Sold(int, string)`, construa `Sale.Sold(8, "noite")` e use `Sale.Sold(seat, session)` no padrão. Atualize toda construção e todo padrão dessa variante. A declaração das outras duas permanece igual.

</details>

---

← [22 · Encerrar operações com defer](../../confiabilidade/verificacao/defer.md) · [Índice da pasta](README.md) · [24 · Variantes genéricas e argumentos variádicos](lotes.md) →
