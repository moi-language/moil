# Quando uma função altera o array

[Índice geral](../../README.md) › [Dados e algoritmos](../README.md) › [Arrays e percursos](README.md)

**Capítulo 11 de 35** · [Índice alfabético](../../indice.md)

[09 · Percorrer uma fila de pedidos](fila.md) · [10 · Quando interromper uma fila](for.md) · **● 11 · Quando uma função altera o array**

O operador anotou quatro ingressos quando deveria ter anotado apenas um. Antes de corrigir a fila, você quer guardar o número original para a conferência. Qual valor deve copiar?

```moi
package tickets

import moilang.library.io.Console

func correct(queue: int[], index: int, quantity: int) {
    queue[index] = quantity
}

func main(): int {
    let queue = [2, 4, 3]
    let before = queue[1]
    correct(queue, 1, 1)
    Console.printline(before)
    Console.printline(queue[1])
    return 0
}
```

**Saída esperada**

```text
4
1
```

A linha `let before = queue[1]` lê um inteiro naquele instante. Quando `correct` escreve na posição 1, a leitura seguinte feita em `main` já enxerga a mudança. A variável `before` continua contendo o inteiro que foi lido antes da chamada.

## Mas a fila foi declarada com `let`!

Compare o alvo das duas operações. Em `queue = [2, 1, 3]` você tenta associar outro array ao nome local. A prévia rejeita essa reatribuição com `MOISL4005`. Já `queue[index] = quantity` escreve em uma posição do array recebido. O exemplo mostra por que ler `let` como garantia de que todo o conteúdo ficará congelado leva a previsões erradas.

A função não declara resultado porque seu efeito é a própria escrita. Quem a chama precisa conhecer esse efeito e fornecer um índice válido. Este exemplo só trata chamadas sequenciais. Ele não estabelece regras de segurança para acessos concorrentes.

## Confira o que aprendeu

Como rejeitar uma posição inválida antes da escrita?

<details>
<summary>Ver resposta</summary>

Declare o retorno `: bool`. Antes da atribuição, use `if index < 0 || index >= queue.len() { return false }`. Depois da escrita, devolva `true`. O operador `||` aceita qualquer uma das duas razões para recusar. Teste -1, 2 e 3 em uma fila com três elementos.

</details>

---

← [10 · Quando interromper uma fila](for.md) · [Índice da pasta](README.md) · [12 · Um recibo com campos nomeados](../modelagem/registros.md) →
