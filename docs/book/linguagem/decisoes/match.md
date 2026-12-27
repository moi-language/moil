# Decisões com enum e match

[Índice geral](../../README.md) › [Linguagem](../README.md) › [Decisões e funções](README.md)

**Capítulo 8 de 35** · [Índice alfabético](../../indice.md)

[06 · Vender o último lugar](condicoes.md) · [07 · Uma regra que pode ser testada](funcoes.md) · **● 08 · Decisões com enum e match**

Uma resposta booleana distingue venda e recusa. Um pagamento em análise exige uma terceira possibilidade. Modele as três decisões em um único tipo para que a tela possa escolher uma mensagem.

```moi
package tickets
import moilang.library.io.Console

enum Decision {
    Sold,
    Refused,
    Pending
}

func message(decision: Decision): string {
    return match decision {
        Decision.Sold -> "emitir",
        Decision.Refused -> "recusar",
        Decision.Pending -> "aguardar"
    }
}

func main(): int {
    Console.printline(message(Decision.Pending))
    return 0
}
```

**Saída esperada**

```text
aguardar
```

## Ler uma expressão match

Cada variante pertence a `Decision`. A função compara a entrada com o padrão à esquerda de cada seta. O lado direito produz a string devolvida por `return`. Escreva o nome qualificado da variante para deixar claro qual decisão você está comparando.

## Deixe uma decisão de fora

Remova a linha de `Decision.Pending`. O erro `MOISL4004` identifica o caso ausente. É uma vantagem de listar as decisões explicitamente. Quando surgir uma quarta variante, a tela terá de decidir o que exibir.

O padrão `_` aceita os casos restantes. Trocar o último padrão por ele faria o programa voltar a compilar, mas passaria a tratar uma futura decisão de cancelamento como espera. Use o curinga quando essa regra geral for intencional. Compare os dois estilos no [teste de exaustividade](../../../../bootstrap/fixtures/MatchExhaustive.moi).

## Quando cada decisão carrega dados diferentes

Com `Sold(int)` e `Refused(string)`, o mesmo enum funciona como uma **união discriminada**. A primeira variante guarda o assento, a segunda guarda o motivo. Veja [como extrair os dados e comparar Moi com TypeScript, C#, Java, Rust e F#](../../tipos/unioes/unioes.md).

## Confira o que aprendeu

Por que evitar dois booleanos independentes para vendido e pendente?

<details>
<summary>Ver resposta</summary>

Eles permitem quatro combinações, inclusive vendido e pendente ao mesmo tempo. O enum expressa somente as três decisões permitidas.

</details>

---

← [07 · Uma regra que pode ser testada](funcoes.md) · [Índice da pasta](README.md) · [09 · Percorrer uma fila de pedidos](../../dados/percursos/fila.md) →
