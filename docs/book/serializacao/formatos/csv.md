# CSV com vírgulas, aspas e campos vazios

[Índice geral](../../README.md) › [Serialização e MON](../README.md) › [JSON e CSV](README.md)

**Capítulo 31 de 35** · [Índice alfabético](../../indice.md)

[30 · Serializar e restaurar um recibo JSON](json.md) · **● 31 · CSV com vírgulas, aspas e campos vazios**

O relatório da bilheteria tem três colunas. O código do assento já contém uma vírgula, o nome da sala usa aspas e a observação está vazia. Tente contar as colunas sem dividir a linha em cada vírgula.

```moi
package tickets
import moilang.library.io.Console
import moilang.library.serialization.csv.CsvRecord

func main(): int {
    let csv = CsvRecord()
    let fields = ["A,8", "Sala \"Sol\"", ""]
    let wire = csv.encode(fields)
    Console.printline(bytesText(wire))
    let decoded = csv.decode(wire)
    if !decoded.isSuccess() { return 1 }
    let row = decoded.valueOr([])
    Console.printline(row.len())
    Console.printline(row[1])
    Console.printline(csv.decode(textBytes("\"A,8")).isSuccess())
    return 0
}
```

**Saída esperada**

```text
"A,8","Sala ""Sol""",""
3
Sala "Sol"
false
```

## Ler um registro

O codificador escreve cada campo entre aspas e duplica as aspas internas. A vírgula de `A,8` pertence ao conteúdo. As duas aspas finais preservam a terceira coluna, que tem comprimento zero. A leitura restaura o nome da sala com as aspas originais.

`encode` entrega um array de bytes representados como `int32[]`. `bytesText` serve aqui para mostrar a representação. A leitura recebe os próprios bytes. O último teste fornece uma aspa inicial sem fechamento e a tentativa falha.

## Onde está o esquema?

O CSV preserva a ordem e o texto. Ele não informa que a segunda coluna é uma sala nem que a terceira pode ficar vazia. Ao receber dados de terceiros, confira o número de colunas antes de acessar `row[1]` e valide cada valor conforme o contrato da aplicação. A classe [CsvRecord](../../../../bootstrap/library/serialization/csv/CsvRecord.moi) trabalha com um registro por chamada.

Compare com o [recibo JSON](json.md), no qual a chave externa identifica o dado. Se a ordem das colunas mudar sem aviso, o CSV pode continuar legível e produzir uma interpretação incorreta.

## Confira o que aprendeu

Qual é a diferença entre deixar a observação vazia e omitir a coluna?

<details>
<summary>Ver resposta</summary>

A string vazia preserva três posições. Removê-la reduz o comprimento para dois. Um leitor que espera três campos deve distinguir os casos.

</details>

---

← [30 · Serializar e restaurar um recibo JSON](json.md) · [Índice da pasta](README.md) · [32 · MON · Moi Object Notation](../mon/objetos.md) →
