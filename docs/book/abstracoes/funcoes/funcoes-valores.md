# Passar comportamento e capturar valores

[Índice geral](../../README.md) › [Tipos e contratos](../README.md) › [Funções como valores](README.md)

**Capítulo 18 de 35** · [Índice alfabético](../../indice.md)

**● 18 · Passar comportamento e capturar valores**

A bilheteria quer contar grupos que cabem na sala e, em outro relatório, grupos grandes. O percurso da fila é igual. Passe a pergunta como argumento.

```moi
package tickets

import moilang.library.io.Console

func countIf<T>(items: T[], matches: func(T) -> bool): int {
    var count = 0
    var i = 0
    while i < items.len() {
        if matches(items[i]) { count = count + 1 }
        i = i + 1
    }
    return count
}

func main(): int {
    let queue = [2, 4, 3]
    let limit = 3
    let fits: func(int) -> bool = (n) -> n > 0 && n <= limit
    Console.printline(countIf<int>(queue, fits))
    Console.printline(countIf<int>(queue, (n) -> n >= 4))
    return 0
}
```

**Saída esperada**

```text
2
1
```

Leia `func(T) -> bool` como o tipo de uma função que examina um elemento e responde sim ou não. Em `(n) -> n >= 4`, a seta separa o parâmetro da expressão que calcula a resposta.

A função `fits` usa `limit`, declarado fora de seu corpo. Essa combinação de função e ambiente é uma **closure**. Em `countIf`, escrevemos `matches(items[i])` para invocá-la. Em `main`, passamos apenas `fits` para permitir que o laço escolha cada argumento.

## Um relatório enganoso

Dois grupos cabem individualmente em três lugares. Juntos, pedem cinco. O limite capturado é o mesmo em todas as avaliações. Para descobrir quantas vendas ocorreriam em sequência, volte ao laço que atualiza o saldo.

## Confira o que aprendeu

Como contar os pedidos inválidos por quantidade?

<details>
<summary>Ver resposta</summary>

Passe `(n) -> n <= 0`. Experimente a fila `[0, -1, 2]`. A resposta deve ser 2.

</details>

---

← [17 · Implementar um contrato com impl](../genericos/trait.md) · [Índice da pasta](README.md) · [19 · Distinguir zero de ausência](../../confiabilidade/resultados/option.md) →
