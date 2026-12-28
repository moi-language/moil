# Propriedades obrigatórias e opcionais

[Índice geral](../../README.md) › [Dados e algoritmos](../README.md) › [Registros e classes](README.md)

**Capítulo 13 · Construção de objetos** · [Índice alfabético](../../indice.md)

Uma sessão publicada precisa de uma sala, um título e uma lista de assentos. A observação do atendente pode ficar para depois.

**Toda propriedade não opcional sem valor inicial deve receber um valor durante a construção do objeto.** Isso vale para números como `int8`, para `string`, para arrays como `int[]` e para outros tipos obrigatórios. Se você escrever o construtor, inicialize essas propriedades em todos os caminhos. Quando a ausência for válida, use `Option<T>`.

## Construir uma sessão pronta para venda

```moi
package tickets
import moilang.library.core.Option
import moilang.library.core.Some
import moilang.library.io.Console

class Session {
    public var room: int8
    public var title: string
    public var seats: int[]
    public var note: Option<string>

    public constructor(room: int8, title: string, seats: int[]) {
        this.room = room
        this.title = title
        this.seats = seats
    }
}

func main(): int {
    let session = Session(2, "Noite", [8, 9])
    Console.printline(session.title)
    Console.printline(session.seats.len())
    Console.printline(session.note.isNone())
    session.note = Some("")
    Console.printline(session.note.isSome())
    return 0
}
```

**Saída esperada**

```text
Noite
2
true
true
```

Em `this.title = title`, o lado esquerdo é a propriedade da sessão e o direito é o parâmetro. Receber o parâmetro não preenche a propriedade automaticamente. A propriedade `note` é opcional e começa vazia. Não foi preciso receber a observação no construtor nem atribuir um valor de texto fictício.

As duas últimas linhas imprimem `true` por razões diferentes. Primeiro, a observação está ausente. Depois de `Some("")`, há uma observação presente cujo texto tem comprimento zero.

## Faça o compilador mostrar o caminho incompleto

Apague apenas `this.title = title` e execute `moil check Main.moi`. O diagnóstico `MOISL4055` aponta a propriedade que ficou sem valor. Agora restaure a atribuição dentro de `if room > 0 { this.title = title }`. A falha continua. O que aconteceria se o número da sala fosse zero?

Atribua em todos os caminhos ou dê à propriedade um inicializador que faça sentido para o domínio. Por exemplo, `public var seats: int[] = []` é adequado quando uma sessão nova realmente começa sem assentos disponíveis. Em uma classe sem construtor explícito, também é possível fornecer os campos obrigatórios pela construção posicional, como no [exemplo de referências](../../metaprogramacao/reflexao/referencias.md).

## Permitir um rascunho sem valores inventados

Se o formulário puder ser salvo antes de o atendente escolher qualquer dado, separe o rascunho da sessão publicada. Substitua o programa anterior por este.

```moi
package tickets
import moilang.library.core.Option
import moilang.library.io.Console

class Draft {
    public var room: Option<int8>
    public var title: Option<string>
    public var seats: Option<int[]>
}

func main(): int {
    let draft = Draft()
    Console.printline(draft.room.isNone())
    Console.printline(draft.title.isNone())
    Console.printline(draft.seats.isNone())
    return 0
}
```

As três linhas imprimem `true`. O construtor sem argumentos funciona porque nenhuma propriedade exige um conteúdo inicial. A forma abreviada `string?` corresponde a `Option<string>`. Para representar ausência explicitamente, importe `moilang.library.core.None` e use `None<string>()`. O literal `null` é rejeitado com `MOISL1003`.

| O que o sistema sabe | Tipo e estado |
| --- | --- |
| A sala ainda não foi escolhida | `Option<int8>` vazio |
| O título foi informado como texto vazio | `Option<string>` com `Some("")` |
| A lista de lugares ainda não foi consultada | `Option<int[]>` vazio |
| A lista foi consultada e não há lugares | `int[]` com `[]` ou uma opção que contém esse array vazio |

## Confira o que aprendeu

Se uma sessão precisa de um título antes da publicação, vale tornar o título da sessão opcional apenas para eliminar o erro do construtor?

<details>
<summary>Ver resposta</summary>

Mantenha o título obrigatório em `Session` e opcional em `Draft`. Ao publicar, valide o rascunho e só então construa a sessão. A inicialização garante que existe uma string. Se o título não puder ser vazio, valide também essa regra.

</details>

---

← [Classes e construtores](classes.md) · [Índice da pasta](README.md) · [Como usar Option](../../confiabilidade/resultados/option.md) →
