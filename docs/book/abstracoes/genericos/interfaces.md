# Políticas de preço com interfaces

[Índice geral](../../README.md) › [Tipos e contratos](../README.md) › [Genéricos, interfaces e traits](README.md)

**Capítulo 16 de 35** · [Índice alfabético](../../indice.md)

[15 · O que uma função genérica pode prometer?](genericos.md) · **● 16 · Políticas de preço com interfaces** · [17 · Implementar um contrato com impl](trait.md)

A sessão da tarde cobra metade do preço. A venda deve conseguir calcular o total sem conhecer o nome de cada promoção. Que operação todas as políticas precisam oferecer?

```moi
package tickets

import moilang.library.io.Console

interface Fare {
    method price(cents: int): int
}

class Regular : Fare {
    public method price(cents: int): int { return cents }
}

class Half : Fare {
    public method price(cents: int): int { return cents / 2 }
}

func quote(fare: Fare, quantity: int): int {
    return fare.price(501) * quantity
}

func main(): int {
    Console.printline(quote(Regular(), 2))
    Console.printline(quote(Half(), 2))
    return 0
}
```

**Saída esperada**

```text
1002
500
```

A interface descreve uma operação sem escolher seu cálculo. Em `class Half : Fare`, a classe declara que implementa o contrato. Ao chamar `fare.price(501)`, o programa usa a implementação da instância recebida.

## Para onde foi o centavo?

Os valores estão em centavos inteiros. Para os números positivos deste exemplo, `501 / 2` resulta em 250. Com dois ingressos, a conta chega a 500. Aplicar a metade ao total de 1002 daria 501.

A assinatura garante que o método recebe e devolve inteiros. A regra de arredondamento ainda precisa ser documentada e testada. Aqui a política é por ingresso.

## Confira o que aprendeu

Qual preço esconderia a diferença entre os dois cálculos?

<details>
<summary>Ver resposta</summary>

Um valor par, por exemplo 500. Guarde pelo menos um preço ímpar no conjunto de testes e use quantidade maior que um.

</details>

---

← [15 · O que uma função genérica pode prometer?](genericos.md) · [Índice da pasta](README.md) · [17 · Implementar um contrato com impl](trait.md) →
