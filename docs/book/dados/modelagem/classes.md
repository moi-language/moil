# Quem pode alterar o saldo?

[Índice geral](../../README.md) › [Dados e algoritmos](../README.md) › [Registros e classes](README.md)

**Capítulo 13 de 35** · [Índice alfabético](../../indice.md)

[12 · Um recibo com campos nomeados](registros.md) · **● 13 · Quem pode alterar o saldo?**

Com dois atendentes na mesma sessão, é fácil passar o saldo inicial duas vezes. Vamos criar uma bilheteria e pedir que ela própria valide e desconte cada venda.

```moi
package tickets

import moilang.library.io.Console

class BoxOffice {
    private var available: int

    public constructor(capacity: int) {
        this.available = capacity
    }

    public method sell(requested: int): bool {
        if requested <= 0 || requested > this.available {
            return false
        }
        this.available = this.available - requested
        return true
    }

    public method remaining(): int {
        return this.available
    }
}

func main(): int {
    let room = BoxOffice(5)
    Console.printline(room.sell(2))
    Console.printline(room.sell(4))
    Console.printline(room.remaining())
    return 0
}
```

**Saída esperada**

```text
true
false
3
```

A chamada `BoxOffice(5)` cria uma instância. O construtor recebe a capacidade e a guarda no campo da instância atual, indicado por `this`. O parâmetro `capacity` só é necessário na construção. O campo `available` continua disponível nas chamadas seguintes.

O campo é `private`. De fora da classe, a operação pública `remaining()` consulta o saldo e `sell` concentra as regras para alterá-lo. O exemplo pressupõe capacidade inicial não negativa.

## O que o construtor precisa garantir?

`available` é um inteiro obrigatório sem inicializador. Remova a atribuição no construtor e observe `MOISL4055`. O mesmo requisito vale para `int8`, `string` e arrays. Quando a informação puder faltar, modele a propriedade com `Option<T>`. Experimente uma sessão pronta e um rascunho no [laboratório de inicialização](inicializacao.md).

## Uma consulta que vende duas vezes

Imagine escrever `if room.sell(2) { room.sell(2) }`. A chamada na condição já desconta os ingressos. Se ela tiver sucesso, a segunda chamada tentará vender mais dois. Para imprimir a decisão e usá-la depois, guarde `let accepted = room.sell(2)` e consulte `accepted` quantas vezes precisar.

## Laboratório de vendas

Substitua as três impressões de `main` por um laço sobre `[2, 4, 3]`. Em cada volta, chame `room.sell` uma única vez e imprima `room.remaining()`. Compare o resultado com o [percurso manual da fila](../percursos/fila.md). Se o saldo voltar a cinco entre os pedidos, verifique se você deixou o construtor dentro do laço.

## Confira o que aprendeu

Como simular duas sessões independentes?

<details>
<summary>Ver resposta</summary>

Crie `let evening = BoxOffice(5)` e faça a segunda venda em `evening`. Ela será aceita. A primeira sessão continuará com três lugares e a segunda ficará com um.

</details>

---

← [12 · Um recibo com campos nomeados](registros.md) · [Índice da pasta](README.md) · [14 · Reconstituir o saldo por recursão](../recursao/recursao.md) →
