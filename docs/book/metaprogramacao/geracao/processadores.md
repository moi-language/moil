# Macros, processadores e templates

[Índice geral](../../README.md) › [Metaprogramação](../README.md) › [Geração de código](README.md)

**Capítulo 28 de 35** · [Índice alfabético](../../indice.md)

[27 · Gerar uma declaração como texto](fontes.md) · **● 28 · Macros, processadores e templates** · [29 · Conversões entre modelos com @From](conversoes.md)

Em vez de criar um arquivo novo para cada ingresso, você quer que o compilador acrescente duas operações à classe marcada. Uma depende de um argumento da anotação. A outra lê o campo do ingresso em execução.

```moi
package tickets
import moilang.library.io.Console

macro Badge(prefix: string) on class

@Processor(Badge)
class BadgeProcessor {
    public static method process(context: MacroContext): void {
        context.requireField("seat")
        context.generate(template {
            public method label(): string { return context.arguments().prefix }
        })
        context.generate(template {
            public method number(): int { return seat }
        })
    }
}

@Badge(prefix: "Fila A")
class Ticket { public var seat: int }

func main(): int {
    let ticket = Ticket(8)
    Console.printline(ticket.label())
    Console.printline(ticket.number())
    return 0
}
```

**Saída esperada**

```text
Fila A
8
```

## Siga a declaração até a chamada

1. `macro Badge(prefix: string) on class` declara o parâmetro e o tipo de declaração aceito.
2. `@Processor(Badge)` associa um processador à macro. `requireField("seat")` registra o requisito sobre o modelo.
3. Cada `context.generate(template { ... })` descreve um método a emitir. O compilador resolve o prefixo informado em `@Badge`. O acesso a `seat` continua sendo uma leitura de cada instância.
4. `main` chama os métodos gerados como os demais métodos públicos.

## Inspecione o que o compilador produziu

```sh
moil build Main.moi --emit-generated --macro-report -o Badge.mlbc
moil Badge.mlbc run
```

Procure `label()` e `number()` no relatório. O primeiro corpo contém o texto da fila. O segundo lê o campo. A prévia pode mostrar `int32` para o tipo escrito como `int`.

## Por que a expansão pode falhar?

Mude `public var seat` para `private var seat`. O requisito de campo deixa de ser atendido e a prévia emite `MOISL4046`. Confira também o tipo de retorno e possíveis colisões entre métodos. O processador aceita um conjunto restrito de operações. Veja [os limites de geração](../../../architecture/metaprogramming.md) antes de tentar executar código arbitrário no processador.

## Confira o que aprendeu

Duas instâncias com lugares diferentes exigem duas expansões?

<details>
<summary>Ver resposta</summary>

A anotação é da classe. O prefixo é comum, enquanto `number()` consulta o campo da instância que recebeu a chamada.

</details>

---

← [27 · Gerar uma declaração como texto](fontes.md) · [Índice da pasta](README.md) · [29 · Conversões entre modelos com @From](conversoes.md) →
