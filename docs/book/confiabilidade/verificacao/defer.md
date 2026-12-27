# Encerrar operações com defer

[Índice geral](../../README.md) › [Erros e testes](../README.md) › [Testes e limpeza](README.md)

**Capítulo 22 de 35** · [Índice alfabético](../../indice.md)

[21 · Testar propriedades de uma venda](testes.md) · **● 22 · Encerrar operações com defer**

Ao auditar uma venda, o leitor do registro precisa saber quando a operação terminou, inclusive em uma recusa antecipada. Como evitar repetir o encerramento em cada retorno?

```moi
package tickets

import moilang.library.io.Console

func audit(order: int): bool {
    Console.printline("inicio")
    defer { Console.printline("fim") }
    if order <= 0 { return false }
    defer { Console.printline("pedido verificado") }
    return true
}

func main(): int {
    Console.printline(audit(0))
    Console.printline(audit(2))
    return 0
}
```

**Saída esperada**

```text
inicio
fim
false
inicio
pedido verificado
fim
true
```

Ao atingir um `defer`, a função registra trabalho para a saída do escopo. A primeira chamada retorna cedo. Naquele ponto só o encerramento foi registrado. Na segunda, os dois blocos foram alcançados e são executados em ordem inversa.

## Por que o booleano vem por último?

A chamada exterior a `printline` precisa primeiro receber o resultado de `audit`. A função conclui seus blocos pendentes antes que o chamador imprima o retorno.

Em uma rotina que adquire dois recursos dependentes, registre a liberação de cada um logo após obtê-lo. Assim o segundo pode ser encerrado enquanto o primeiro ainda existe. O exemplo cobre retornos normais, inclusive antecipados. Ele não demonstra recuperação após interrupção do processo.

## Confira o que aprendeu

E se o primeiro defer ficar abaixo do if?

<details>
<summary>Ver resposta</summary>

O pedido zero retornará antes de registrar qualquer encerramento. A primeira sequência ficará apenas com `inicio` e `false`.

</details>

---

← [21 · Testar propriedades de uma venda](testes.md) · [Índice da pasta](README.md) · [23 · Enum como união discriminada](../../tipos/unioes/unioes.md) →
