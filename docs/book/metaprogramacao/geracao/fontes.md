# Gerar uma declaração como texto

[Índice geral](../../README.md) › [Metaprogramação](../README.md) › [Geração de código](README.md)

**Capítulo 27 de 35** · [Índice alfabético](../../indice.md)

**● 27 · Gerar uma declaração como texto** · [28 · Macros, processadores e templates](processadores.md) · [29 · Conversões entre modelos com @From](conversoes.md)

Uma ferramenta lê o esquema da bilheteria e escreve uma estrutura Moi. Aqui há dois programas. O primeiro descreve o campo e imprime o segundo. Inspecione a saída antes de compilá-la.

```moi
package tickets
import moilang.library.io.Console
import moilang.library.meta.MetaRecord
import moilang.library.meta.MoiSource

func main(): int {
    let fields = MetaRecord()
    if !fields.addField("seat", "int") { return 1 }
    let source = MoiSource.emitStruct("Ticket", fields)
    if source == "" { return 2 }
    Console.printline("package generated")
    Console.print(source)
    Console.printline("func main(): int { return Ticket(8).seat - 8 }")
    return 0
}
```

**Saída esperada**

```text
package generated
struct Ticket {
    public var seat: int
}
func main(): int { return Ticket(8).seat - 8 }
```

## Compilar o resultado

Na pasta do exemplo, execute em um terminal com redirecionamento de saída, escolhendo um nome de arquivo livre.

```sh
moil run Main.moi > Generated.moi
moil check Generated.moi
moil run Generated.moi
```

O programa gerado termina com código zero porque lê 8 e subtrai 8. Uma mensagem de depuração impressa junto da declaração também iria para `Generated.moi`. Mantenha a saída destinada ao compilador livre de texto auxiliar.

## Em que momento cada erro aparece?

1. `MetaRecord.addField` tenta incluir o campo. Se você usar `"2seat"`, o programa gerador retorna 1 sem emitir a estrutura.
2. `MoiSource.emitStruct` produz a declaração em ordem de inserção. Um nome de estrutura inválido ou um registro sem campos produz texto vazio.
3. O segundo `moil check` verifica se o restante do programa combina com a declaração. Troque apenas o nome cadastrado de `seat` para `place`. O gerador aceita o identificador, mas a leitura de `.seat` fica desatualizada.

Para emitir literais com aspas e interpolação, use `MoiSource.quote` e verifique seu resultado. O [exemplo completo da biblioteca](../../../../bootstrap/fixtures/projects/meta/Main.moi) também testa nomes repetidos.

## Confira o que aprendeu

Por que o primeiro moil check não encontra um campo incorreto dentro da última string?

<details>
<summary>Ver resposta</summary>

Na primeira compilação, a linha impressa é texto. Somente quando o texto é lido como fonte é que o compilador resolve o acesso ao campo.

</details>

---

← [26 · Reflexão e referências de membros](../reflexao/referencias.md) · [Índice da pasta](README.md) · [28 · Macros, processadores e templates](processadores.md) →
